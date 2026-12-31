# 00. Executive summary

*[Türkçe](tr/00_EXECUTIVE_SUMMARY.md)*

Subject: the `iyilang/iyi` repository at commit `510ea8d857` (29 December 2026, on the way to 0.23.0), and the released compiler 0.22.0.
Method: reading the implementation, and running both compilers. Every experiment (E1 to E17) is listed with its commands and results in [01](01_CURRENT_COMPILER_AUDIT.md#experiments).
Nothing in the compiler, its runtime, tests or build was changed.

## Evidence labels used in all documents

| Label | Meaning |
|---|---|
| **VERIFIED** | Confirmed in the implementation, or by running it |
| **PARTIALLY VERIFIED** | Some of it was seen working; completeness is uncertain |
| **NOT IMPLEMENTED** | Confirmed missing |
| **UNKNOWN** | Needs further investigation, execution or hardware |
| **PROPOSED** | A suggestion of these documents. It does not exist |

No physical microcontroller was used. Everything said to "run" ran in QEMU.

## The central answer

> How can iyi evolve into a portable, predictable, low-level systems language able to replace C and C++ on microcontrollers, without losing its application side?

By adding a **freestanding profile** beside the hosted one, not by changing the hosted one, and by giving the compiler **a second way out for its IR** before writing new native back ends. The front end, the type system, the IR and much of the language are fit for it today. The targets, the linker, the runtime and the library are not.

## The finding that changes the plan

**iyi is removing LLVM.** The brief assumes LLVM as the common back end. That was true of 0.22.0. It is not true of the compiler that will be 0.23.0:

- The decision is recorded as made: `SPEC.md:9442`, and 0.24.0 deletes the LLVM-based compiler (`CONTRIBUTING.md:20`).
- The new compiler has its own code generators for x86-64, AArch64 and WebAssembly only (`src/compiler/native/targets.iyi:41`). **VERIFIED**
- It refuses every microcontroller triple tried: `arm-none-eabi`, `thumbv7em-none-eabihf`, `riscv32-unknown-none-elf`, `avr-unknown-unknown` (E9). **VERIFIED**

So 0.22.0 can produce Cortex-M and AVR code, and its successor cannot. Any plan built on 0.22.0's LLVM back end is built on something with a removal date.

**The way through exists.** The new compiler's IR is textual and close to LLVM's. A 30-line research script turned it into LLVM IR, and the same iyi program then ran on an emulated Cortex-M3 and an emulated 32-bit RISC-V (E12). **VERIFIED**, as an experiment and not as a product.

```mermaid
flowchart LR
  S[iyi source] --> F[Front end<br/>works today] --> L[Lowering to iyi IR<br/>works today]
  L --> N[Native back ends<br/>x86-64, AArch64, wasm32]
  L -. PROPOSED, shown in E12 .-> X[IR export] --> V[External LLVM<br/>ARM, RISC-V, AVR]
  L -. PROPOSED, later .-> T[Native Thumb-2 and RV32 back ends]
  V --> E[Firmware ELF]
  T --> E
```

## What works today

| | 0.22.0 | 0.23 development |
|---|---|---|
| Code with no GC, no OS, no allocator, no runtime | VERIFIED (E1, E2) | VERIFIED (E10) |
| Cortex-M machine code | VERIFIED (E1) | NOT IMPLEMENTED; through exported IR VERIFIED (E12) |
| RV32 machine code | NOT IMPLEMENTED; through edited LLVM IR VERIFIED (E8) | NOT IMPLEMENTED; through exported IR VERIFIED (E12) |
| Interrupt handler, vector table, `.data`/`.bss` start-up written in iyi | VERIFIED (E2) | UNKNOWN (not repeated; the start-up of E12 is C) |
| Volatile register access | VERIFIED (E5) | VERIFIED (E11) |
| Calling C and being called from C on ARM | VERIFIED (E4) | Structs by value go wrong through the wasm32 lowering (E13) |
| Any of it documented or supported by the project | No | No |

One small program (a thermostat with an interrupt and overflow checks) came to 1,024 bytes in iyi and 1,027 in C at the speed setting, and 736 against 680 at the size setting (E3). This is one program. It shows there is no built-in overhead; it is not a benchmark.

## Answers to the executive questions

1. **Is the current architecture technically suitable?** The front end, IR and lowering: yes, VERIFIED by E10 and E12. The back end, linker and runtime: only as patterns to follow; none of them serves a microcontroller as it is.
2. **Can it be extended without a major rewrite?** Yes. The runtime is already separable (`--prelude empty`), and the back end is entered in three places (`src/compiler/native/targets.iyi:3`). A native 32-bit back end is large new work, but it is an addition.
3. **The five most critical blockers.**
   1. No microcontroller target in the compiler after 0.22.0, and LLVM leaving.
   2. No supported freestanding profile: a custom prelude is refused (`src/compiler/loader.iyi:1400`), so everything above `primitives.iyi` must be rebuilt by hand.
   3. No memory model without the collector: `Class.new` silently becomes a call to `malloc` (E6).
   4. No way to place a symbol in a linker section from source (E7), and an own ELF linker that writes only 64-bit static-PIE Linux executables.
   5. No agreement with the project. The specification does not mention microcontrollers, and the direction taken in November 2026 (own back ends, no external tools) decides which solution can be accepted.
4. **Which language features first?** A public volatile/register type over primitives that exist; section placement; "allocation is an error" in the embedded profile; the ABI of the chosen target. See [03](03_LANGUAGE_REQUIREMENTS.md).
5. **How should the runtime change?** It should not. A second, small runtime is added beside it: no collector, no scheduler, a panic hook, optional allocator. See [04](04_MEMORY_AND_RUNTIME_MODEL.md).
6. **Can LLVM be the common back end?** Technically yes, as an *external* tool reading exported IR. Inside the compiler, no: the project has decided against it. See [14](14_ARCHITECTURAL_DECISIONS.md), ADR-1.
7. **Which architectures first?** ARMv7-M/ARMv8-M Mainline (Cortex-M3, M4, M33), then RV32IMC. AVR and Xtensa later; Cortex-M0+ after a decision on atomics.
8. **Which hardware first?** Emulator first, then Raspberry Pi Pico 2 (RP2350) with a debug probe: it has Cortex-M33 and RISC-V cores in one chip, so portability can be tested with everything else held still. ESP32-C3 second. See [12](12_DEVELOPMENT_ROADMAP.md#first-hardware).
9. **How are vendor SDKs integrated?** By linking. iyi declares C functions with `lib` today and can be called from C. What is missing is a binding generator and a correct ABI per target. See [07](07_C_INTEROPERABILITY.md).
10. **The realistic path to replacing C/C++?** Not wholesale. First a firmware's application layer in iyi on top of a C SDK, then drivers for a few chips in iyi, then whole firmware for those chips. C and C++ stay where certified toolchains, vendor support or unusual chips decide.
11. **What can a solo developer deliver?** See the table below.
12. **First sprint?** [12](12_DEVELOPMENT_ROADMAP.md#first-sprint): make E12 reproducible with one command, with tests in an emulator, outside the compiler repository; and ask the maintainers one question.

### What a solo developer can deliver

These are planning judgements, not measurements. They assume one experienced developer working full time. Somebody learning embedded development on the way, or working evenings, should expect two to four times as long.

| By | Realistic | Not realistic |
|---|---|---|
| 3 months | IR export path, freestanding profile as a package, QEMU tests on ARM and RISC-V, LED, button and serial on one board | A native back end |
| 6 months | GPIO, UART, timer, I2C, ADC on one chip; the same examples on its RISC-V cores; static memory model; flash command | Several chip families |
| 12 months | A second chip family, C SDK linking with generated bindings, an optional allocator, debugging instructions, ten documented examples | Wi-Fi, USB host, certification |
| 18 months | FreeRTOS bindings, ESP32-C3 through ESP-IDF, a first native Thumb-2 back end **if** the project wants one | Parity with Rust's or C's ecosystem |

## Final assessment

| | |
|---|---|
| **Technical feasibility** | Shown for small programs on two architectures in emulators. Unknown for hardware, for large programs, and for anything that allocates |
| **Architectural risks** | The IR text is an internal format (`; iyi-ir 1`) and may change at any commit; 32-bit targets have no precedent for splitting 64-bit integers in the native back ends |
| **Development complexity** | Low for the profile and the IR path; medium for HAL and tooling; high for a native 32-bit back end |
| **Critical dependencies** | The maintainers' agreement; an external LLVM until native back ends exist; a stable IR or an export made for the purpose |
| **Recommended order** | Agreement and IR export, freestanding profile, one chip, second architecture, C SDKs, RTOS, more chips, native back ends |

This project is **not** ready for embedded use. It is ready for the work to begin.

## The documents

| | |
|---|---|
| [01](01_CURRENT_COMPILER_AUDIT.md) | What the compiler is, with file references, and the experiments |
| [02](02_COMPILER_ARCHITECTURE.md) | How targets could be added; five routes compared |
| [03](03_LANGUAGE_REQUIREMENTS.md) | Language features: present, partial, missing |
| [04](04_MEMORY_AND_RUNTIME_MODEL.md) | The runtime, and one without it |
| [05](05_TARGET_AND_PLATFORM_ARCHITECTURE.md) | Architecture, chip, board, profile |
| [06](06_HARDWARE_ABSTRACTION_LAYER.md) | HAL and registers |
| [07](07_C_INTEROPERABILITY.md) | C and vendor SDKs |
| [08](08_BARE_METAL_AND_RTOS.md) | Start-up, interrupts, RTOS |
| [09](09_TOOLCHAIN_AND_DEBUGGING.md) | Build, flash, debug |
| [10](10_TESTING_AND_BENCHMARK_STRATEGY.md) | Tests and benchmarks |
| [11](11_COMPETITOR_ANALYSIS.md) | What to learn from others |
| [12](12_DEVELOPMENT_ROADMAP.md) | Phases, hardware, first sprint |
| [13](13_RISKS_AND_TECHNICAL_DEBT.md) | Risks |
| [14](14_ARCHITECTURAL_DECISIONS.md) | Decisions proposed, with alternatives |
