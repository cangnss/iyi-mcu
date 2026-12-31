# 05. Target and platform architecture

## Ten things that are easily mixed up

| Concept | Example | Who should know it | Today |
|---|---|---|---|
| CPU architecture | ARMv7E-M, RV32IMC | Compiler | Names only: `src/compiler/platform/target.iyi:17` |
| Target triple | `thumbv7em-none-eabihf` | Compiler | Parsed; every microcontroller triple is refused later |
| ABI | AAPCS soft or hard float, ilp32 | Compiler | Four, none 32-bit ARM or RISC-V: `src/compiler/lower/c_abi.iyi:89` |
| MCU family | STM32F4, RP235x | Chip package | NOT IMPLEMENTED |
| MCU model | STM32F401RE: 512 KB flash, 96 KB RAM | Chip package | NOT IMPLEMENTED |
| Board | Nucleo-F401RE: LED on PA5 | Board package | NOT IMPLEMENTED |
| BSP | Names for the board's LED, button, serial port; clock set-up | Board package | NOT IMPLEMENTED |
| HAL | `Pin`, `Uart`, `I2c` | Chip package, over shared traits | NOT IMPLEMENTED |
| RTOS | FreeRTOS, Zephyr | RTOS package | NOT IMPLEMENTED |
| Tools | LLD, picotool, probe-rs | Build tool | NOT IMPLEMENTED |

**The line is drawn after the third row.** The compiler learns architectures and ABIs. Everything about chips and boards is data and libraries in packages. This fits what exists: the compiler has no notion of a chip, `iyi.mod` already carries packages with versions, and compile-time flags already select code.

```mermaid
flowchart BT
  subgraph Compiler
    ISA[Architecture] --> TT[Triple] --> ABI
  end
  subgraph Packages
    CORE[core library] --> HALT[HAL traits]
    HALT --> CHIP[chip: rp235x, stm32f4, esp32c3]
    CHIP --> BOARD[board: pico2, nucleo-f401re]
    DRV[drivers: sensors, displays] --> HALT
    RTOS[freertos, zephyr] --> CORE
  end
  ABI --> CORE
  BOARD --> APP[Application]
  DRV --> APP
```

A driver depends on the traits only, never on a chip. An application names a board, or a chip when it has its own hardware.

## Is it compatible with the compiler?

| Need | Finding |
|---|---|
| Choose code by architecture | `{% if flag?(:x) %}`; flags come from the triple (`src/compiler/platform/flags.iyi:8`) and from `-D`. VERIFIED |
| Choose code by chip | `-D rp2350` works like any flag. VERIFIED that `-D` exists |
| Traits as interfaces | `trait` with abstract methods, checked at the definition. A generic call within a module is specialised (R-4). Whether a trait call *across* modules costs an indirect call in firmware: UNKNOWN, must be measured. `SPEC.md:53` says it passes a dictionary |
| Packages | `iyi.mod`, minimal version selection, checksums. VERIFIED |
| Features inside an architecture | `--mattr` and `--mcpu` do not change the code in 0.23. With exported IR they are given to LLVM |

The third row matters. A HAL that costs an indirect call for each pin write would lose the comparison with C. The specification offers a way out, `@[Monomorphize]`, marked as a recommendation in its Appendix B.

## Descriptions as data (PROPOSED)

One file per chip and one per board, read by the build tool. TOML is chosen because the standard library has a reader for it (`src/std/toml.iyi`).

```toml
# chips/rp2350.toml            PROPOSED
name   = "rp2350"
family = "rp235x"

[[core]]
name   = "arm"
triple = "thumbv8m.main-none-eabihf"
cpu    = "cortex-m33"

[[core]]
name   = "riscv"
triple = "riscv32-none-elf"
cpu    = "hazard3"

[memory]
flash = { origin = 0x10000000, length = "4M" }
ram   = { origin = 0x20000000, length = "512K" }

[image]
kind  = "uf2"
block = "rp2350"    # the boot ROM's metadata block
```

```toml
# boards/pico2.toml            PROPOSED
chip  = "rp2350"
flash = "picotool"

[pins]
led = 25
```

From this the tool makes the linker script, the LLVM options and the flash command. Values above are for illustration; each must be taken from the datasheet when the file is written.

## Runtime profile is a separate axis

`--profile bare | rtos | freestanding` chooses the runtime ([04](04_MEMORY_AND_RUNTIME_MODEL.md)); the board chooses the chip. `pico2` with `bare` and `pico2` with `rtos` share every line of the HAL.

## Architectures, in order

| | Why there | Main obstacle |
|---|---|---|
| 1. ARMv7-M, ARMv7E-M (Cortex-M3, M4) | Widest use; emulators exist; VERIFIED here | None through LLVM |
| 2. ARMv8-M Mainline (Cortex-M33) | The first board | Secure state at start on some chips |
| 3. RV32IMC(A) | The portability test; simple instruction set; VERIFIED here in an emulator | Interrupt entry; atomics without the A extension |
| 4. ARMv6-M (Cortex-M0, M0+) | RP2040 and cheap parts | No compare-and-exchange. Volatile must use `:not_atomic` (E5) |
| 5. Xtensa (ESP32, S3) | Popular boards | Needs Espressif's LLVM fork; two register-window ABIs |
| 6. AVR | Arduino Uno | 16-bit pointers and separate flash address space; `Int32` everywhere is costly. 0.22 produced an object, nothing was run |
| Cortex-A, RV64 without an OS | Different problem: MMU, caches | Not part of this plan. With Linux, AArch64 is supported already |

## Acceptance criteria

- Adding a chip of a known architecture changes no file of the compiler and no file of `core`.
- One application source builds for two chips of different architectures with only the board name changed.
- An unknown board, pin or profile is refused with the list of known ones.
