# 12. Development roadmap

**Assumptions about time.** One experienced developer, full time. The figures are judgement, not measurement. Part time, or learning embedded systems on the way: two to four times as long. Waiting for reviews by the compiler's maintainers is not included.

**Order.** The brief suggested building the compiler part first. This plan differs in one point: C interoperability by *linking* (6a) comes early, because it is cheap and useful alone.

```mermaid
flowchart LR
  P0[0 Audit<br/>done] --> P1[1 Freestanding<br/>and IR export]
  P1 --> P2[2 Memory and<br/>low-level features]
  P1 --> P6a[6a iyi object<br/>in a C project]
  P2 --> P3[3 ARM and RISC-V]
  P3 --> P4[4 Start-up,<br/>first board]
  P4 --> P5[5 core and HAL]
  P5 --> P6b[6b Bindings]
  P6b --> P7[7 RTOS]
  P7 --> P8[8 More chips]
  P5 --> P9[9 Tooling and<br/>production readiness]
  P8 --> P9
```

## Three levels, not to be confused

| Level | Means | Reached after |
|---|---|---|
| **Minimum viable** | LED, button, serial and a timer on one board, one command, emulator tests, no allocation | Phase 4 |
| **Production-ready** | Two chip families, tested on hardware in CI, debugger with line numbers, stable releases, documented limits | Phase 9, for the listed chips only |
| **A C/C++ alternative in general** | Many vendors, safety certification, long-term support | Not in any plan of this size |

## Phase 0. Audit and feasibility

Done by these documents. Open items: the maintainers' view; a run on hardware; larger programs.

## Phase 1. Freestanding compiler architecture

| | |
|---|---|
| 1. Objective | Any iyi program without a heap becomes an ELF for ARM or RV32 with one command, repeatably |
| 2. Compiler | `--emit ir` for layout-only targets; two 32-bit layouts ([02](02_COMPILER_ARCHITECTURE.md)). Until accepted: a tool built from the compiler's sources |
| 3. Language | None |
| 4. Runtime | A named freestanding entry: `--prelude empty` and a package on top |
| 5. Library | The start of `core`: numbers, `times`, reading strings, printing to a sink |
| 6. Tooling | A real translator from iyi IR to LLVM IR that refuses what it does not know |
| 7. Depends on | Phase 0 |
| 8. Risks | IR format changes; the change is refused upstream |
| 9. Complexity | Medium; 4 to 8 weeks |
| 10. Accepted when | 30 programs give the host's output on both emulators; a deliberate fault in the translator is caught |
| 11. Deliverables | Translator, package, tests in CI |
| 12. Before the next | An answer from the maintainers, whatever it is |

## Phase 2. Memory model and low-level features

| | |
|---|---|
| 1. Objective | Firmware code that cannot allocate by accident, and can say where things go |
| 2. Compiler | P3 (allocation refused), P2 (sections, alignment) |
| 3. Language | Two annotations; a public name for volatile access (P1) |
| 4. Runtime | Panic hook; allocator hook |
| 5. Library | `Register`, `FixedArray`, `RingBuffer`, `Pool`; `std/int` as it is |
| 6. Tooling | A check of the object for `malloc`, as a stand-in until P3 |
| 7. Depends on | 1 |
| 8. Risks | Annotations need agreement; computed constants (E17) |
| 9. Complexity | Medium; 4 to 6 weeks |
| 10. Accepted when | Criteria of [04](04_MEMORY_AND_RUNTIME_MODEL.md) hold; volatile tests at every level |
| 11. Deliverables | `core` 0.1, two proposals upstream |
| 12. Before the next | No open question about memory in the profile's documentation |

## Phase 3. ARM Cortex-M and RISC-V targets

| | |
|---|---|
| 1. Objective | Two architectures held to clang's behaviour |
| 2. Compiler | AAPCS32 and ilp32 in `c_abi.iyi` |
| 3. Language | None |
| 4. Runtime | compiler-rt helpers linked in; forced atomics on RV32IMC |
| 5. Library | Interrupt masking for each architecture |
| 6. Tooling | ABI generator against clang |
| 7. Depends on | 1 |
| 8. Risks | ARM's floating-point variants; Cortex-M0+ atomics |
| 9. Complexity | Medium; 4 to 6 weeks |
| 10. Accepted when | 30 signatures pass both ways, on each ABI |
| 11. Deliverables | A table of targets with tiers |
| 12. Before the next | Emulator tests run on every change |

## Phase 4. Start-up, and the first board

| | |
|---|---|
| 1. Objective | The first real LED |
| 2. Compiler | None |
| 3. Language | None |
| 4. Runtime | Reset, `.data`/`.bss`, vectors, fault handler, in iyi |
| 5. Library | Clocks, GPIO, timer, UART of one chip |
| 6. Tooling | Linker script from the chip's description; image; flash; `mcu new`, `run`, `doctor` |
| 7. Depends on | 2, 3 |
| 8. Risks | The first contact with hardware: boot ROM, clocks, wiring. **The least certain step of the plan** |
| 9. Complexity | Medium to high; 4 to 8 weeks |
| 10. Accepted when | LED, button and serial work after 1,000 resets; a newcomer does it in 15 minutes |
| 11. Deliverables | First public release |
| 12. Before the next | **Go or no-go.** If hardware shows faults of the approach, stop here and rethink |

## Phase 5. Embedded library and HAL

| | |
|---|---|
| 1. Objective | A sensor project from start to end |
| 2. Compiler | Measure trait calls across modules; ask for specialisation if they cost |
| 3. Language | None |
| 4. Runtime | None |
| 5. Library | I2C, SPI, ADC, PWM, watchdog; five drivers |
| 6. Tooling | Register generator from SVD |
| 7. Depends on | 4 |
| 8. Risks | Abstraction too early; breadth instead of depth |
| 9. Complexity | High; 8 to 12 weeks |
| 10. Accepted when | Ten examples; hardware tests of [10](10_TESTING_AND_BENCHMARK_STRATEGY.md) pass; no `@[Unsafe]` in examples |
| 11. Deliverables | HAL 0.1, guide in English and Turkish |
| 12. Before the next | Somebody else has built something with it |

## Phase 6. C and C++ SDKs

| | |
|---|---|
| 1. Objective | 6a: an iyi object in a vendor project. 6b: generated bindings |
| 2. Compiler | None beyond phase 3 |
| 3. Language | None |
| 4. Runtime | Library entry: no reset handler |
| 5. Library | Shims for CMSIS and one SDK |
| 6. Tooling | Binding generator with static assertions |
| 7. Depends on | 6a: 1. 6b: 3 |
| 8. Risks | Inline functions and macros; SDK versions |
| 9. Complexity | 6a low, 2 weeks. 6b medium, 6 to 8 weeks |
| 10. Accepted when | Criteria of [07](07_C_INTEROPERABILITY.md) |
| 11. Deliverables | Two example projects, the generator |
| 12. Before the next | ESP-IDF component works |

## Phase 7. RTOS

| | |
|---|---|
| 1. Objective | Tasks, queues and mutexes of FreeRTOS in iyi's manner |
| 2. Compiler | Refuse a capturing block for a task, at compile time if possible |
| 3. Language | None |
| 4. Runtime | RTOS profile |
| 5. Library | `freertos` package, static objects only |
| 6. Tooling | Stack reports |
| 7. Depends on | 6 |
| 8. Risks | Data races that iyi does not see |
| 9. Complexity | Medium; 6 weeks |
| 10. Accepted when | 24-hour test of [08](08_BARE_METAL_AND_RTOS.md) |
| 11. Deliverables | ESP32-C3 example with Wi-Fi through ESP-IDF |
| 12. Before the next | One of the examples in daily use |

## Phase 8. More architectures and chips

| | |
|---|---|
| 1. Objective | Show that a chip is data and a library, not a compiler change |
| 2. Compiler | ARMv6-M atomics; Xtensa through Espressif's LLVM; AVR only on demand. Native Thumb-2, if the project wants it |
| 3. Language | None |
| 4. Runtime | Architecture packages |
| 5. Library | STM32F4, nRF52; a shared trait package |
| 6. Tooling | A guide for porting a chip |
| 7. Depends on | 5 |
| 8. Risks | Upkeep grows with each chip |
| 9. Complexity | High; 6 to 10 weeks for a chip family; a native back end 6 months and more |
| 10. Accepted when | A chip is added by a person who did not write the first |
| 11. Deliverables | Two more families |
| 12. Before the next | An owner for each supported chip |

## Phase 9. Tooling, debugging, readiness

| | |
|---|---|
| 1. Objective | Something one can depend on |
| 2. Compiler | Line information through the IR |
| 3. Language | None |
| 4. Runtime | Fault reports with file and line |
| 5. Library | Versions, deprecation rules |
| 6. Tooling | Hardware in CI, size budgets, debug command |
| 7. Depends on | 5, 8 |
| 8. Risks | One maintainer |
| 9. Complexity | High; it never ends. 3 months for a first state |
| 10. Accepted when | Six months without a miscompilation found by a user; benchmarks public |
| 11. Deliverables | 1.0 for the listed chips |
| 12. Next | Decided by users |

## Time

| Month | Reached |
|---|---|
| 3 | Phases 1 to 3, start of 4 |
| 6 | Phases 4 and 6a, half of 5: **minimum viable** |
| 12 | Phases 5 and 6b, start of 7 |
| 18 | Phase 7, one more chip family, or a first native back end; not both |
| 24 and later | Production-ready for two or three chip families |

## First hardware

| | Pico 2 (RP2350) | Pico (RP2040) | STM32 Nucleo-F4 | ESP32-C3 | nRF52840 DK |
|---|---|---|---|---|---|
| Core | Cortex-M33 **and** RV32 | Cortex-M0+ | Cortex-M4F | RV32IMC | Cortex-M4F |
| Through exported IR | Expected; M33 code generated with 0.22, not run | Atomics fail (E5) | Nearest to what was run | Expected | Expected |
| Difficulty at start | Boot metadata block | Second-stage boot loader | Lowest: starts from flash | Vendor boot loader or image format | Low |
| Built-in debug probe | No: a second board or a Debug Probe | No | Yes, with a serial port | USB-JTAG on many boards | Yes |
| Flashing without tools | Drag and drop (UF2) | Drag and drop | Copy to a drive | esptool | Tool |
| Emulator | None found in QEMU's list | None found | QEMU has relatives (F405) | Espressif's QEMU fork | Renode has nRF52840 |
| Wi-Fi | No (Pico 2 W: separate chip) | No | No | Yes | Bluetooth |
| Relevance | Two architectures, one set of peripherals | Large user base | Industry | IoT, large user base | Low power |

Prices change and were not checked; the DK is by far the most expensive of these.

**First: Raspberry Pi Pico 2, together with a debug probe.** Not for its popularity, but because it lets the second architecture be tested with the same peripherals, the same HAL and the same wiring. If something fails on RISC-V, the board is not the reason. The chip's cores can be chosen at boot between Cortex-M33 and Hazard3 ([product brief](https://datasheets.raspberrypi.com/rp2350/rp2350-product-brief.pdf)).

Its weakness is bring-up without a built-in debugger. Whoever wants the easiest first day should take an **STM32 Nucleo** instead; the plan works with it, and it is the recommended *second manufacturer* in phase 8 in any case.

**Second architecture:** the RISC-V cores of the same chip, then **ESP32-C3** as a different RISC-V chip from another vendor.

**Before any of them:** the two emulators used here.

### What the first milestone must contain

Compiler output; the ELF; the linker configuration and its source; the start-up code; the flash procedure; a video or log of the board; instructions to attach a debugger. All in one repository, repeatable by a stranger.

## First sprint

Two weeks. No compiler change.

| | Task | Done when |
|---|---|---|
| 1 | Repository `iyi-mcu` with the two emulator programs of E12 | `make test` runs both and compares the output |
| 2 | Translator rewritten: parses the IR, refuses unknown constructs | An invented instruction is refused by name |
| 3 | Pin the versions of iyi's sources and of LLVM; script that builds the tool | Works on a clean Linux and a Mac with 8 GB plus swap (building the compiler needed more than 8 GB here) |
| 4 | Start-up and vector use in iyi on 0.23-dev, as E2 did on 0.22 | No C file in the ARM test |
| 5 | Five ABI tests that *show* today's failure (E13), and one computed constant (E17) | The first marked as expected failures, the last green |
| 6 | A question to the maintainers, with E12 attached: would `--emit ir` for targets without a back end be welcome? | Sent |
| 7 | Order the board and the probe | |

Task 6 can change everything after it. It should be sent in the first days, not at the end.
