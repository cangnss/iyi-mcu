# 03. Language requirements

What iyi's language has for low-level work, checked by compiling. "0.23" means the development compiler of [01](01_CURRENT_COMPILER_AUDIT.md#experiments).

## Feature by feature

| Feature | Class | Evidence and notes |
|---|---|---|
| Raw pointers | **Already supported** | `Pointer(T)`, `T*`: `src/iyi/primitives.iyi:214`. VERIFIED on ARM |
| Address to pointer | **Already supported** | `Pointer(UInt32).new(0x40020014_u64)`. The address is written as 64 bits on every target. VERIFIED (E5) |
| Pointer arithmetic | **Already supported** | `+` by an `Int64` count of elements, `-`: `src/iyi/primitives.iyi:245`. `[]` belongs to the prelude, not to the primitives |
| Pointer casting | **Already supported** | `.as(Pointer(UInt8))`. VERIFIED (E2) |
| Struct memory layout | **Already supported** in `lib` | C layout, `sizeof`, `alignof`, `offsetof` answered correctly for ARM. VERIFIED |
| Struct layout outside `lib` | **Partially supported** | `@[Extern]` exists in the compiler: `src/compiler/semantic/top_level.iyi:10677`. Not compiled here; the probe failed earlier, on `property`, a macro of the prelude. PARTIALLY VERIFIED |
| Packed structs | **Already supported** | `@[Packed]` in `lib`: size 5 for a byte and a word, offset 1. VERIFIED |
| Unions | **Already supported** | `lib` unions. VERIFIED |
| Alignment control | **Missing** | No annotation. The IR has the property. Requires a compiler change |
| Bitfields | **Missing** | No syntax and no C bitfields in `lib`. A library can serve; see [06](06_HARDWARE_ABSTRACTION_LAYER.md) |
| Volatile access | **Partially supported** | The operation exists and is right: `IyiAtomic.load(p, :not_atomic, true)`: `src/iyi/primitives.iyi:267`. VERIFIED (E5, E11). It has no public name and hides in an atomics struct |
| Atomic operations | **Already supported**, by target | Add, exchange and compare-exchange become `ldrex`/`strex` on Cortex-M4. On Cortex-M0+ they become library calls that do not exist. VERIFIED for loads and stores |
| Inline assembly | **Already supported** in 0.22 on ARM | Operands, clobbers, `volatile`. VERIFIED (`mrs`, `dsb`, `wfi`). In 0.23 the text passes through the IR unchecked; its own assemblers know x86-64 and AArch64 |
| Compile-time evaluation | **Partially supported** | Macros and `{% if flag?(...) %}`. No evaluation of ordinary functions at compile time |
| Constants with a computed value | **Partially supported** | Initialised at run time, by the program's main function when there is no prelude. **A firmware that enters elsewhere reads zero** (E17). VERIFIED |
| External functions | **Already supported** | `lib X; fun f(...); end`, variadics included. VERIFIED (E4) |
| C ABI | **Already supported** on 0.22 ARM; **missing** for 32-bit targets in 0.23 | E4, E13 |
| Symbol names | **Already supported** | A top-level `fun name` exports the name unmangled; `fun systick = "SysTick_Handler"` chooses it. VERIFIED |
| Linker section | **Missing** | No annotation (E7). The IR has `section`. Requires a compiler change |
| Weak symbols | **Missing** in source | The IR has weak linkage: `src/compiler/backend/llvm/translate.iyi:24`. Requires a compiler change |
| Static variables | **Already supported** | `@@x : Int32 = 0` in a type. Placed in `.data` or `.bss`. VERIFIED (E2) |
| Static arrays | **Partially supported** | `StaticArray(T, N)` as `uninitialized` storage: VERIFIED. Its constructors and `[]` are in `std` |
| Interrupt handlers | **Already supported** on Cortex-M | An exported `fun` without arguments is enough there. VERIFIED (E2, SysTick). RISC-V needs a different prologue and return |
| Naked functions | **Already supported** | `@[Naked]`. VERIFIED that it compiles on ARM with 0.22 |
| Uninitialised memory | **Already supported** | `x = uninitialized T`. VERIFIED |
| Unsafe operations | **Already supported** | `@[Unsafe("why")]` on the module: `SPEC.md:10278` |
| Overflow checks | **Already supported** | `+` checks, `&+` wraps. The handler is a function the program defines. VERIFIED (E2) |
| Closures passed to C | **Partially supported** | Works on 0.22 (E4). On 0.23 a helper must be defined (E14) |

## Do we need what others have?

| Concept | Verdict | Reason |
|---|---|---|
| `unsafe` | Exists | `@[Unsafe("why")]` marks a module. A block form was considered and rejected by the project, with counts: `SPEC.md:10441`. Do not reopen it |
| `volatile` | As a library type, not a keyword | Volatile belongs to an access, not to a variable. See below |
| `extern "C"` | Exists | `lib` for calling out, top-level `fun` for being called |
| `no_mangle` | Exists | It is what a top-level `fun` is |
| `link_section` | Needed | An annotation; see below |
| `inline` | Exists | `@[AlwaysInline]`, `@[NoInline]` |
| `comptime` | Not now | Macros suffice for register definitions. Tables computed at build time are a comfort, not a blocker |
| `no_std` | Needed, as a build profile | `--prelude empty` is its mechanism. It lacks a name, a library and a promise |

## Proposals

> Everything in this part is **PROPOSED**. None of it compiles today, unless it says so.

### P1. Volatile access with a name (priority 1, library only)

A register type over the primitive that exists. **This one compiles today** in a file marked unsafe (E2, E5 are built on it):

```crystal
struct Register
  def initialize(@address : UInt64)
  end

  def value : UInt32
    IyiAtomic.load(Pointer(UInt32).new(@address), :not_atomic, true)
  end

  def value=(value : UInt32) : Nil
    IyiAtomic.store(Pointer(UInt32).new(@address), value, :not_atomic, true)
  end
end
```

Asked of the project: a documented home for it, for instance `Pointer(T)#read_volatile` and `#write_volatile` beside the other primitives, so that embedded code does not depend on the insides of `Atomic`.

Acceptance: at `--release`, N accesses in source are N load or store instructions, in order, of the right width, on every supported core.

### P2. Placement (priority 1, small compiler change)

```crystal
@[Section(".vectors")]          # PROPOSED
@[Align(256)]                   # PROPOSED
```

The IR carries both already, so the work is in `src/compiler/semantic/top_level.iyi:9257`, its counterpart for class variables, and the lowering. Until then a linker script can build a vector table from plain symbols, as E2 did.

### P3. "Nothing here allocates" (priority 1, compiler)

In the embedded profile without an allocator, `Class.new`, an array literal, string interpolation and a closure that captures should be refused at the line that writes them. Today the line compiles and the *linker* complains of `malloc` (E6). The language server and `iyi check` would then show it while typing.

### P4. Interrupt functions (priority 2)

Cortex-M needs nothing. For RISC-V either a call convention (`@[CallConvention("RISCV_Interrupt")]`: the annotation exists, this value does not) or a small naked entry that saves registers and calls the `fun`. Begin with the second: it needs no compiler change.

### P5. Integer widths (priority 2, library)

`primitives.iyi` crosses `Int32`, `Int64`, `UInt8`, `UInt64` and `Float64` only, on purpose (`src/iyi/primitives.iyi:13`). Registers are `UInt32`, `UInt16` and `UInt8`, and in 0.22.0 `UInt32` had not even `&+` there; 0.23-dev took `&` and `&+` on it without an import. `std/int` adds the rest. `std/int` compiles without the prelude on 0.23-dev (E16, VERIFIED), so the embedded core library can use it as it is instead of writing the integer tower again.

### P6. Sizes in the type's width (priority 3)

Lengths are `UInt64` in the runtime's interfaces even on 32-bit targets. On a Cortex-M this costs registers and code. Measure before changing anything.
