# 14. Architectural decisions

All are **PROPOSED**. None has been discussed with the maintainers of iyi. Those marked "upstream" need them.

## ADR-1. How code for a microcontroller is made

**Context.** LLVM leaves the compiler in 0.23.0, by a decision that is recorded and carried out (`SPEC.md:9442`). No native back end serves a microcontroller.

**Decision.** Export iyi's IR and translate it outside the compiler to LLVM IR. Native Thumb-2 and RV32 back ends later, if the project wants them, checked against this path.

**Alternatives.**

| | Why not |
|---|---|
| Keep 0.22.0 | No fixes, no future; ARM and AVR only |
| Put LLVM back | Reverses a decision of November 2026 that removed Crystal and LLVM for good reasons |
| Native back ends first | Months before the first result, with nothing to compare them with |
| Emit C | A real alternative: stable output, every vendor's compiler, including Xtensa. Costs a new back end; C's undefined behaviour must be avoided on purpose; debugging through `#line`. **The fallback if the IR route is refused or proves unstable** |
| WebAssembly on the chip | Needs a host program in C and much more memory |

**Consequences.** An embedded developer needs LLVM installed; a user of iyi does not. The translator must follow the IR.

**Evidence.** E12. **Upstream:** yes, for a supported `--emit ir`.

## ADR-2. Where embedded support lives

**Decision.** In its own repository and packages. The compiler gets only what no package can do: layouts, ABIs, annotations, diagnostics.

**Reason.** The compiler's policy, its CI and its release rhythm fit another kind of program. TinyGo shows that separation can work.

**Consequence.** Less attention from the project; freedom to be wrong quickly.

| Compiler repository | `iyi-mcu` repository | Later, own packages |
|---|---|---|
| `platform/target.iyi`: triples | Translator, build tool | Chip HALs |
| `ir/layout.iyi`: two layouts | `core` library | Boards |
| `lower/c_abi.iyi`: two ABIs | Start-up code for ARM and RISC-V | Drivers |
| Section and alignment annotations | Chip and board descriptions | `freertos` |
| Refusal of allocation | Emulator and hardware tests | HAL traits |

Proposed layout, the smallest that serves:

```text
iyi-mcu/
  core/          numbers, fixed collections, formatting
  arch/arm/      reset, vectors, interrupts
  arch/riscv/
  chips/rp2350/  chip.toml, registers, HAL
  boards/pico2/  board.toml, names
  tool/          the mcu command, the translator
  examples/
  test/          emulator, hardware
```

Chips move to repositories of their own when somebody other than the author owns one.

## ADR-3. No collector on microcontrollers

**Decision.** Static memory and the stack by default; an allocator only when the program names one; no collector.

**Alternatives.** A small mark-and-sweep collector: pauses cannot be predicted. Reference counting: a change to the compiler and the language.

**Consequence.** Much of `std` cannot be used. The hosted collector is untouched.

**Upstream:** the refusal of allocation (P3).

## ADR-4. Volatile is a property of an access

**Decision.** A `Register` type and, asked of the project, public volatile reads and writes on `Pointer`. No keyword and no volatile variables.

**Reason.** C's experience: `volatile` on a variable hides which accesses matter. The primitive exists and works (E5, E11).

## ADR-5. The compiler does not know chips

**Decision.** Architectures and ABIs in the compiler, chips and boards as data and code in packages.

**Consequence.** `iyi build --board` does not exist; the build tool has it.

## ADR-6. Vendor SDKs are linked, not rewritten

**Decision.** iyi is a guest in the vendor's build for Wi-Fi, USB, radio and RTOS. GPIO, UART, timers, I2C, SPI and ADC are written in iyi, since they are small and are what users touch.

**Consequence.** Two ways to build: as an image and as a library. Both from the start.

## ADR-7. No RTOS and no scheduler of our own

**Decision.** Bindings to FreeRTOS first. `group` and `spawn` are not available on microcontrollers.

**Reason.** The project's own rule: a platform that cannot carry the model gets nothing rather than an imitation.

## ADR-8. First hardware

**Decision.** Two emulators, then Raspberry Pi Pico 2 with a debug probe, then its RISC-V cores, then ESP32-C3, then an STM32.

**Alternative.** STM32 Nucleo first, for its built-in debugger. Right for somebody who has no second board for a probe. The plan does not change.

**Not chosen.** RP2040: its Cortex-M0+ lacks the atomic instructions (E5). It can follow.

## ADR-9. Traits after the second chip

**Decision.** No shared HAL traits until two chip families of two manufacturers have a HAL.

**Reason.** An interface taken from one chip describes that chip.

## ADR-10. Claims need a measurement

**Decision.** "Smaller", "faster", "safer than C" appear in public only with a program, a command and a number that others can repeat, including those where iyi loses.

**Reason.** It is also the compiler project's own habit: its README names the command behind each number.

## Decisions left open

| | Needs |
|---|---|
| How much of `std` can the profile's core library share? | `std/int` can be used (E16); the others must be tried |
| `-Oz` or `-O2` by default? | Benchmarks |
| probe-rs or OpenOCD as the default? | A trial on Mac, Linux and Windows |
| Compile-time evaluation of functions | A use that macros cannot serve |
| AVR at all? | Demand. 16-bit pointers would touch much of the library |
