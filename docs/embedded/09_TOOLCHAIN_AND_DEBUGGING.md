# 09. Toolchain, flashing and debugging

## Today

| | State |
|---|---|
| `iyi build --target T --cross-compile` | Writes an object and prints a link command. For supported targets only |
| `--emit obj` | Exists: `src/compiler/command/driver.iyi:2563` |
| `--link-flags` | Exists, for hosted links: `src/compiler/command/driver.iyi:2639` |
| Linker script, memory map | NOT IMPLEMENTED |
| BIN, HEX, UF2 | NOT IMPLEMENTED |
| Flash, debug, size commands | NOT IMPLEMENTED |
| Debug information | DWARF for x86-64 and AArch64: `src/compiler/native/obj/dwarf_info.iyi`. For exported IR: UNKNOWN, not tried |

## Tools to use, not to write

| Job | Choice | Notes |
|---|---|---|
| Code | LLVM's `llc` or `clang` | With route B. Version pinned; the script of E12 had to remove flags that LLVM 18 does not know |
| Link | LLD, from the same LLVM | VERIFIED with linker scripts (E2, E12) |
| Small runtime helpers | compiler-rt builtins, or libgcc | 64-bit division on ARM asks for `__aeabi_ldivmod`. VERIFIED as an undefined symbol |
| BIN, HEX | `llvm-objcopy` | |
| UF2 | picotool, or 100 lines of iyi | The format is simple |
| Flash and debug, ARM and RISC-V | **probe-rs** first | It takes ELF, BIN and HEX, and serves a debugger over GDB and DAP ([crate page](https://docs.rs/crate/probe-rs/latest)); probes: CMSIS-DAP, J-Link, ST-Link, FTDI ([site](https://probe.rs/)) |
| Alternatives | OpenOCD with GDB; J-Link's and ST's own tools | For chips probe-rs lacks |
| ESP32 | esptool, through `idf.py` | |
| GNU toolchains | Only where a vendor SDK demands them | They then link; iyi gives an object |

## One command for the user (PROPOSED)

The brief's examples put `flash` and `debug` into `iyi`. **Recommendation: not yet.** The project has decided that the compiler starts no host tool (`SPEC.md:9459`). A separate program, called `mcu` here, can start what it likes, can change weekly, and can be written in iyi with `std/process` and `std/toml`.

| Command | Does |
|---|---|
| `mcu new blink --board pico2` | A project with one program that works |
| `mcu build` | ELF and the board's image; prints flash and RAM used |
| `mcu run` | Builds, flashes, shows the board's output. With `--board qemu-m3`, an emulator |
| `mcu test` | Tests in the emulator, or on a board |
| `mcu size` | What takes the space, by function |
| `mcu debug` | Starts the debug server and says how to attach |
| `mcu doctor` | Which tools are missing, and the command that installs each |

`doctor` is not a luxury. The worst part of embedded work for a newcomer is the first hour.

If it proves itself, the project can decide whether `iyi build --board` should exist.

### Inside `mcu build`

```mermaid
flowchart LR
  A[board.toml, chip.toml] --> L[linker script]
  S[*.iyi] -->|iyi, emit ir| I[IR] --> T[LLVM IR] -->|llc| O[object]
  O --> K[LLD]
  L --> K
  C[C files, vendor libraries] --> K
  K --> E[ELF] --> U[UF2 / BIN / HEX]
  E --> Z[size report]
```

## Settings

| Setting | Proposal |
|---|---|
| Optimization | Size by default (`-Oz`), since flash is the usual limit. iyi's own tiers have no size level (`src/compiler/ir/opt/pipeline.iyi:67`); LLVM's does the work |
| Debug build | Checks and messages kept, optimizer at `-Og`-like |
| Debug symbols | Always in the ELF; they do not go to the chip |
| Linker script | Generated; a project may give its own |
| Dependencies | `iyi.mod` as it is |
| Reproducible builds | Pin iyi, LLVM and the packages; no dates and no paths in the image; two builds compared in CI |

## Debugging

| | State and plan |
|---|---|
| Breakpoints by function name | Work with any symbol table. PARTIALLY VERIFIED: symbols are in the ELF |
| Lines and variables | UNKNOWN for exported IR. Needs line information in the IR text and in the translator |
| Printing | Serial first; later RTT through the probe, which needs no pins |
| Panics | Message with file and line |
| Fault handler | HardFault prints the program counter and the cause; the tool turns it into a line |

Until line information works, embedded iyi is debugged with prints. That is a real handicap against C and must be in the user documentation.

## Acceptance criteria

- On a clean Mac and a clean Linux, from nothing to a blinking LED in at most five commands and 15 minutes, by somebody who has not done it before.
- `mcu build` twice gives the same bytes, on two machines.
- The size report adds up to the linker's sections.
- A breakpoint on a line of iyi stops there, on ARM.
