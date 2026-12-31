# 04. Memory and runtime model

## The hosted runtime today

| Part | Where | Lines | Needs | Fit for a microcontroller |
|---|---|---|---|---|
| Prelude: heap, collector, platform layer, printing | `src/iyi/prelude.iyi` | 13,852 | An operating system or a WASI host | No |
| Concurrency: scheduler, fibers, channels | `src/iyi/concurrency.iyi` | 9,447 | epoll, kqueue or IOCP; fiber stacks | No |
| Threads and stop-the-world | `src/iyi/thread.iyi` | 1,800 | Kernel threads, signals | No |
| Machine operations | `src/iyi/primitives.iyi` | 366 | Nothing | **Yes** |

| Behaviour | Finding | Evidence |
|---|---|---|
| Collector | iyi's own, precise in the heap, on every hosted target. `-Dgc_none` is gone in 0.23: `src/compiler/command/removed.iyi:59` | VERIFIED |
| Heap | Grown from the system in arenas; on wasm32 by `memory.grow` | VERIFIED: `src/iyi/prelude.iyi:10494` |
| Stacks | 256 KiB for each task: `src/iyi/concurrency.iyi:780` | VERIFIED. More than most microcontrollers have in all |
| Start-up | `_start` relocates the program, sets up thread-local storage, calls `main` | VERIFIED: `src/compiler/native/driver.iyi:1135` |
| Globals with a literal | In `.data`/`.bss` | VERIFIED (E2) |
| Globals with a computed value, with the prelude | On first use, guarded by `src/iyi/prelude.iyi:12557` | VERIFIED |
| Panics | Print, run `defer`s from a list, exit. No unwinding tables needed | VERIFIED: `src/iyi/prelude.iyi:12624` |
| Errors | Values in a union, not exceptions | VERIFIED: `SPEC.md:2229` |
| System calls | Raw on Linux, libraries elsewhere | VERIFIED |
| Smallest hosted program | 234 KB release on x86-64 Linux (E15) | VERIFIED |

Two of these are gifts to embedded use. **Errors are values and panics do not unwind**, so there is nothing like C++'s exception tables to remove.

## The key question

**Can iyi execute a program without a collector, an operating system, a dynamic allocator or a hosted runtime?**

**Yes. VERIFIED** on Cortex-M3 with 0.22.0 (E2), and with 0.23-dev through exported IR on Cortex-M3 and RV32 (E12). What such a program can use is small: primitives, functions, blocks, structs, class methods and class variables, and whatever library it brings.

What it cannot use, and what happens:

| Construct | Without a heap | Evidence |
|---|---|---|
| `yield` and blocks | Fine: inlined, no allocation | VERIFIED: a block became two instructions |
| Structs, tuples, unions of values | Expected to be fine | PARTIALLY VERIFIED |
| `Class.new` | Compiles and calls `malloc` | VERIFIED (E6) |
| `Array`, `Hash`, `String` building | Not in `primitives.iyi`; the prelude's need the heap | VERIFIED |
| String literals | Fine: constants in flash | VERIFIED (E2) |
| `group`, `spawn`, `sleep`, channels | Not available | VERIFIED |
| A constant with a computed value | **Zero**, unless the start-up code calls the program's `main` | VERIFIED (E17) |

## Runtime profiles (PROPOSED)

```mermaid
flowchart TD
  P[primitives.iyi<br/>shared by all] --> H[Hosted<br/>today's prelude]
  P --> C[core<br/>numbers, strings to read, fixed arrays, formatting to a sink]
  C --> B[Bare-metal<br/>start-up, panic hook, interrupts]
  C --> R[RTOS<br/>tasks and locks of the RTOS]
  C --> F[Freestanding<br/>no assumptions: kernels, C libraries]
  A[alloc: optional] -.-> B
  A -.-> R
```

| | Hosted | Freestanding | Bare-metal | RTOS |
|---|---|---|---|---|
| Entry | `main` | Functions called by others | Reset handler | A task of the RTOS |
| Collector | Yes | No | No | No |
| Allocation | Free | None | None, or opt-in | None, or the RTOS heap |
| Panic | Message, exit 1 | A function the user defines | Message to a sink, then halt or reset | Suspend or reset |
| Concurrency | iyi's | None | Interrupts | The RTOS's |
| Library | `std` | `core` | `core` + HAL | `core` + bindings |

The hosted profile does not change. The collector is not removed anywhere.

## Memory for embedded programs (PROPOSED)

In order of preference, and of implementation:

1. **Static.** Class variables and `StaticArray`. Size known at link time. Works today.
2. **Stack.** Structs, tuples, `uninitialized StaticArray`. Works today. Its depth is not checked; see below.
3. **Fixed collections.** `FixedArray(T, N)`, `RingBuffer(T, N)`, `FixedString(N)`: an ordinary library of structs. A full collection answers an error value, never grows.
4. **Pools.** `Pool(T, N)` hands out and takes back slots of one size in constant time. Safe to use from an interrupt only with the interrupt masked.
5. **Explicit allocator, opt-in.** The program names a region; `Class.new` is allowed only then. Two kinds are worth having: a bump allocator that never frees, for set-up at start, and later a general one.
6. **A collector: not planned.** TinyGo offers one and says of it that its performance is ["highly unpredictable as any allocation may trigger a garbage collection cycle"](https://tinygo.org/docs/reference/usage/important-options/). A later study may revisit it for chips with megabytes of memory.

### What `Class.new` should do

| Profile | Behaviour |
|---|---|
| No allocator (default) | Refused at compile time, with the line and the remedy ([03](03_LANGUAGE_REQUIREMENTS.md), P3) |
| Allocator chosen | Calls it. Memory exhausted is a panic with the size asked for |

The hook exists: the lowering looks for the program's own allocator before it falls back to `malloc` (`src/compiler/lower/primitives.iyi:1109`).

### Who frees?

Without a collector nobody does, and iyi has no ownership rules that could. This is the deepest open question of the whole plan. Three answers, from the least to the most ambitious:

| | Consequence |
|---|---|
| Never free (static, stack, pools, bump at start) | Safe, and how much careful firmware is written. **Recommended** |
| Explicit `free` | Use after free becomes possible in a language that forbids it elsewhere; only in `@[Unsafe]` modules |
| Ownership or reference counting | A language change on the scale of Rust's or Swift's. Out of scope |

So iyi can replace C where C uses static memory. Where firmware depends on a heap that frees, it cannot do so safely yet. This limit should be stated in public.

## Guarantees worth promising

| Guarantee | How it is held |
|---|---|
| No hidden allocation | P3, and a test that the object has no undefined `malloc` |
| RAM and flash known at link time | Sizes from the ELF, printed by the build |
| Stack depth known | Later: a call-graph report. Until then a painted stack measured at run time, and a guard region where the chip has an MPU |
| No work before `main` but copying and clearing | Computed constants are run by the start-up code, which must call the program's `main` (E17), or are refused |

## Acceptance criteria

- The whole `core` library compiles with `--prelude empty` for ARM and RV32, with no undefined symbol but the panic function.
- An empty bare-metal program is under 1 KB of flash and 64 bytes of static memory on Cortex-M4, without its vector table.
- Ten programs that allocate are each refused at the right line.
- Every hosted gate of the repository gives the result it gave before.
