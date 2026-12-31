# 10. Testing and benchmarks

## The project's own standard

The repository holds each claim with a *gate*: a script in `bench/` that compares, and a mutation that proves the comparison can fail (described in `SPEC.md:9491`). Embedded work should follow it: **a test that has never been seen to fail proves nothing.**

## Layers

| Layer | Runs on | When | Needs |
|---|---|---|---|
| 1. Code generation | Host | Each change | LLVM tools |
| 2. ABI against clang | Emulator | Each change | QEMU, clang |
| 3. Programs | Emulator | Each change | QEMU |
| 4. Peripherals | Renode where it models the chip | Daily | Renode |
| 5. Hardware | A board on a desk, later a runner | Before a release | Board, probe |

## 1. Compiler tests

| Test | Holds that | Today |
|---|---|---|
| Target compilation | Every test program compiles for every triple | E1, E12 by hand |
| Layout | `sizeof`, `alignof`, `offsetof` equal clang's for 100 structs, packed and not | A few VERIFIED |
| ABI | 30 signatures both ways | Six VERIFIED on 0.22 (E4) |
| Pointers | Arithmetic and casts at the ends of the address space | Not done |
| Volatile | Two equal stores stay two; a discarded load stays; order kept; at every optimization level | VERIFIED for one case (E5, E11) |
| Atomics | No library call, on each core that has the instruction; refused on cores without | One failure known: Cortex-M0+ with `:monotonic` (E5) |
| Inline assembly | Operands, clobbers, a wrong instruction is an error at build | Partly |
| Sections | Symbol is in the section named | NOT IMPLEMENTED |
| No hidden allocation | The object has no undefined `malloc` | Can be done today with `llvm-nm` |
| Translator | Every instruction, type and intrinsic of the IR has a case, or is refused by name. Never passed through unknown | The E12 script passes unknown text through: **it must not be used as it is** |
| Checked arithmetic | Overflow panics at each width, at each optimization level | VERIFIED for `Int32` addition |

A differential test is worth more than all of these: generate random small programs without input or allocation, run them on the host's native back end and in the emulator, and compare the output. The repository has generators for its own back ends (`bench/native_amd64_gen.py`) to start from.

## 2. Emulators

| | Covers | Use for | Limits |
|---|---|---|---|
| QEMU, `lm3s6965evb` | Cortex-M3, serial, SysTick | Core tests. **Used here** | Old chip, few peripherals |
| QEMU, `mps2-an386`, `mps2-an505` | Cortex-M4, Cortex-M33 | FPU and ARMv8-M code | No vendor peripherals |
| QEMU, `netduinoplus2`, `olimex-stm32-h405` | STM32F405 | A first look at STM32 registers | Part of the peripherals |
| QEMU, `microbit` | Cortex-M0, nRF51 | ARMv6-M code | |
| QEMU, `virt` (riscv32) | RV32 | RISC-V core tests. **Used here** | No chip |
| Renode | Many chips with peripherals; scripted tests | I2C, SPI and sensors without hardware | Support differs by chip; check each |

Boards of QEMU are listed in [its documentation](https://qemu.readthedocs.io/en/master/system/target-arm.html), Renode's in [its own](https://renode.readthedocs.io/en/latest/introduction/supported-boards.html). Whether Renode models RP2350 or ESP32-C3 well enough is UNKNOWN; neither was found in the pages read. Espressif keeps a QEMU fork for its chips (not tried).

**An emulator does not prove**: timing, clocks, boot ROMs, flash wait states, errata, electrical behaviour. An emulator may also accept accesses that hardware refuses.

## 3. Hardware tests

Each has a wiring that lets the board check itself: an output wired to an input.

| | Scenario | Pass |
|---|---|---|
| GPIO | Output wired to input, 10,000 changes | All seen |
| UART | TX wired to RX, all 256 bytes, three speeds | No loss at 115,200 for an hour |
| SPI | MOSI wired to MISO, then a flash chip's ID | Exact |
| I2C | A sensor's ID; then the wire pulled out | ID right; an error value, not a hang |
| ADC | A PWM output through a resistor and capacitor | Within a stated error |
| PWM | Measured by a timer input | Within 1% |
| Interrupts | A pin raises 100,000 of them | None lost at the stated rate |
| DMA | Memory to memory, then UART | Bytes right; nothing beyond the buffer changed |
| Timer | Against the computer's clock for ten minutes | Within the crystal's tolerance |
| Watchdog | Program stops on purpose | Reset, and the cause is reported |
| Power and reset | 1,000 power cycles through a switched hub | All start |

Safety: these use USB power and 3.3 V signals only. No test involves mains voltage.

## 4. Benchmarks

### Rules

1. The same algorithm, the same types and widths, the same peripherals.
2. The same LLVM version for clang and for iyi, so that the language is measured and not the compiler's age. Report GCC as a second line.
3. The same optimization level, each of `-Oz` and `-O3`.
4. **Overflow checks both ways**: iyi with checks against C with `__builtin_add_overflow`, and iyi with `&+` against plain C.
5. Sizes from the linked ELF by section. Times from the cycle counter on hardware, not from an emulator.
6. Sources, commands and raw numbers published. A result that iyi loses is published too.

### What to measure

| | How |
|---|---|
| Flash, static RAM | `llvm-size` |
| Stack | Painted memory, highest mark after the test |
| Execution time | `DWT.CYCCNT` on Cortex-M, `mcycle` on RISC-V |
| Interrupt latency | Pin in, pin out, logic analyser; 10,000 samples; the worst case, not the mean |
| Start-up | Reset to the first instruction of the application |
| Energy | A power profiler, for a duty-cycled sensor program; relative values only |

Programs: blink; the thermostat; CRC-32; a FIR filter (integers and floats); a Modbus RTU parser; JSON-like formatting; a queue between an interrupt and the main loop. C++ versions use the ordinary style of the field: no exceptions, no RTTI.

### Results so far

| Program | Setting | iyi 0.22 | C, clang 18 |
|---|---|---|---|
| Thermostat, with overflow checks, Cortex-M3 | Speed | 1,024 bytes | 1,027 bytes |
| | Size | 736 (`-Oz`) | 680 (`-Os`) |

One program, one core, two different LLVM versions, `.text`+`.data`+`.bss`. **No speed has been measured. No claim of superiority may be drawn from this.**

## Acceptance criteria for the strategy itself

- A pull request gets its answer from layers 1 to 3 within ten minutes.
- Every layer has at least one deliberate fault that it is shown to catch.
- The benchmark page is generated by one command.
