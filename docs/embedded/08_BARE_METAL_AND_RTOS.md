# 08. Bare metal and RTOS

## Bare metal

### Who does what

| Task | Today | Proposed owner |
|---|---|---|
| Reset handler | VERIFIED in iyi: a top-level `fun reset : NoReturn` (E2) | Architecture package |
| Stack pointer | Cortex-M loads it from the vector table. RISC-V needs two instructions of assembly (E8, E12) | Vector table; a naked `fun` |
| Copying `.data`, clearing `.bss` | VERIFIED in iyi (E2) | Architecture package |
| Vector table | VERIFIED, written by the linker script from symbols, since a symbol cannot be placed from source (E7) | Linker script now, `@[Section]` later |
| Linker script | Written by hand (E2) | Generated from the chip's description |
| Interrupt handlers | VERIFIED on Cortex-M: an exported `fun` (E2) | User code through the HAL |
| Clocks and PLLs | Not touched | Chip package |
| Panic | VERIFIED: `__crystal_raise_overflow` is defined by the program and prints (E2) | Profile, with a hook |
| Boot metadata | RP2350 needs a block that its boot ROM finds, without which it does not start an image ([a description](https://metebalci.com/blog/using-a-pico2-rp2350-without-the-pico-sdk-build-system/)) | Chip package |
| Constants computed at run time | Set only by the program's `main`; otherwise zero, silently (VERIFIED, E17) | Start-up calls `main`; a test holds it |

The compiler's part is small: right code, exported names, sections. **No start-up code should go into the compiler.**

### Start of a program

```mermaid
sequenceDiagram
  participant ROM as Boot ROM / hardware
  participant R as reset (iyi)
  participant C as Clock set-up (chip)
  participant A as Application
  ROM->>R: loads SP and PC
  R->>R: copy .data, clear .bss
  R->>C: clocks, watchdog
  C->>A: main (computed constants, then the program)
  A-->>R: a return is a panic
```

The copy loop runs before memory is valid, so it must use volatile accesses and touch no variable. E2's does; a compiler that turned it into a call of `memcpy` would still be right only if `memcpy` were in flash and free of such variables. The test is to read the instructions.

### Memory map

| Region | Contents |
|---|---|
| Flash | Vectors, code, string literals, initial values of `.data` |
| RAM, low | `.data`, `.bss`, pools, optional heap |
| RAM, high | Stack, growing down |

Recommended once it works: put the stack at the *bottom* of RAM, so that an overflow faults instead of overwriting variables.

### Interrupts

| | Cortex-M | RISC-V |
|---|---|---|
| A handler is | An ordinary function | A function that saves all it uses and ends with `mret` |
| In iyi | VERIFIED | Needs a naked entry. NOT IMPLEMENTED |
| Priorities | NVIC | Chip-specific (CLINT, PLIC, Espressif's own) |

**A name that is misspelled must not pass.** If a handler's name matches no vector, the build must fail; in C this mistake costs people days. The generated linker script can check it.

Things a handler must not do: allocate, block, panic with a long message over a slow serial port. The first is held by the profile; the others are documentation.

### Panic

Three choices, set per program: print and halt (development), reset (in the field), or call a function. Messages can be left out to save flash. An overflow check that is never wanted can be written with `&+`; there is no switch to turn all checks off, and none is proposed.

## RTOS

**Do not write one.** Bind what exists.

### Does iyi need its own concurrency abstraction here?

No, not at first. iyi's `group` and `spawn` need a scheduler, growing stacks and a collector's cooperation (`src/iyi/prelude.iyi:39`). On a target that cannot carry them the project's own rule is to give "nothing, not a sequential imitation". The same rule should hold for microcontrollers.

| Concept | FreeRTOS | Zephyr | In iyi, first version (PROPOSED) |
|---|---|---|---|
| Task | `xTaskCreateStatic` | `k_thread_create` | `Task(STACK).start { ... }`, static stack, non-capturing block |
| Mutex | `xSemaphoreCreateMutexStatic` | `k_mutex` | `RtosMutex(T)`, the value reachable only inside `lock { }` |
| Semaphore | `xSemaphoreCreateBinaryStatic` | `k_sem` | `Semaphore` |
| Queue | `xQueueCreateStatic` | `k_msgq` | `Queue(T, N)` of plain values |
| Timer | `xTimerCreateStatic` | `k_timer` | `Every.new(ms, ->f)` |
| From an interrupt | `...FromISR` functions | Mostly the same functions | Separate methods, `send_from_interrupt` |
| Thread-local storage | A few pointers | Compiler TLS | Not offered |

All use the *static* forms: no heap.

| | |
|---|---|
| What the compiler must do | Nothing new. Tasks are C functions with one pointer argument |
| What must be watched | A block given to a task must not capture; the check exists only at run time on 0.23 (E14) |
| Data races | `Share` checks iyi's own `spawn`, not an RTOS task. Say so |
| `Mutex` of `std` | Parks fibers of iyi's scheduler. Must not be used under an RTOS |

Later, and only if the bindings prove themselves, `group` could be built on RTOS tasks. That is research.

### Order

1. **FreeRTOS**, because ESP-IDF contains it: one binding serves ESP32-C3 and bare boards.
2. **Zephyr**, as a guest: an iyi object in a Zephyr application. Its build system and devicetree are not to be reproduced.
3. Others on demand.

## Acceptance criteria

Bare metal:
- One program boots on an emulated Cortex-M3 and an emulated RV32 with start-up code written in iyi only.
- A handler with a wrong name fails the build.
- 1,000 resets of a real board all reach `main`.

RTOS:
- Two tasks and a queue run for 24 hours without heap use, with stack high-water marks reported.
- An interrupt wakes a task through a queue; latency is measured beside the same program in C.
