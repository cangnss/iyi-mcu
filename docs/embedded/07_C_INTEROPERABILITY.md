# 07. C and C++ interoperability

Vendor SDKs hold years of work and errata. iyi should link with them, not rewrite them.

## What works

| | Finding | Evidence |
|---|---|---|
| iyi calls C | `lib X; fun f(...) : T; end` | VERIFIED on Cortex-M3 (E4) |
| C calls iyi | Any top-level `fun` is an exported C symbol | VERIFIED (E4) |
| Structs by value and returned, small and large | Right on ARM with 0.22.0 | VERIFIED (E4) |
| Structs of floats | Not run | UNKNOWN on ARM |
| Variadic functions | Works | VERIFIED (E4) |
| Function pointers, callbacks | `->f(Int32)` and non-capturing procs | VERIFIED on 0.22 (E4); needs a helper on 0.23 (E14) |
| Capturing closures to C | Refused at run time by design | VERIFIED: `src/iyi/prelude.iyi:96` |
| Enums, unions, packed structs in `lib` | Compile | VERIFIED |
| Global variables of C | `$name : T` in a `lib` | VERIFIED (linker symbols in E2) |
| Static libraries and vendor objects | The external linker takes them | VERIFIED for objects |
| `@[Link("name")]` | Names a library for hosted programs | VERIFIED: `src/compiler/platform/linker.iyi:6` |

## What does not

| | Finding |
|---|---|
| The C ABI of 32-bit ARM and RISC-V in 0.23 | NOT IMPLEMENTED. `src/compiler/lower/c_abi.iyi:94` is what an unknown architecture gets. Through wasm32's rules structs travel by address, which is wrong (E13) |
| Generating bindings from C headers | NOT IMPLEMENTED. `iyi bind` was for Crystal libraries, not C headers, and is removed: `src/compiler/command/removed.iyi:14` |
| Macros and `static inline` functions of C | They are no symbols, so nothing can link to them. CMSIS and the Pico SDK consist largely of these |
| C bitfields | No equivalent in `lib` |
| C++ | No name mangling, classes or exceptions. Needs `extern "C"` wrappers. Not planned |

### The rule until the ABI is right

With route B ([02](02_COMPILER_ARCHITECTURE.md)) and wasm32's lowering, pass **only numbers and pointers** to C. Every vendor HAL that takes a pointer to a settings struct, as ST's does, works under it. The ABI tests must come before the rule is lifted.

The rules to implement are public: Arm's AAPCS32 and the RISC-V psABI (ilp32). `CPass` already describes the three ways an aggregate can travel (`src/compiler/lower/c_abi.iyi:36`), so this is an addition to one file.

## The shim: a practical strategy

```mermaid
flowchart LR
  A[iyi application] --> B[Bindings<br/>lib blocks] --> S[shim.c<br/>wraps macros and inline functions] --> V[Vendor SDK<br/>its own build]
  V -->|callbacks| A
```

1. The vendor's build system builds the vendor's code. It is not replaced.
2. A small C file exports what the SDK offers only as macros or inline functions.
3. iyi's object is linked in as one more library with a C entry point.

This is the order of work, too: the first useful thing is an **iyi object inside a C project**, since it needs no start-up code, no linker script and no HAL from us.

## SDK by SDK

| SDK | How it is built | Entry | What iyi needs | Difficulty |
|---|---|---|---|---|
| CMSIS-Core | Headers, nearly all inline | None | A shim, or a few functions rewritten: NVIC, SysTick, barriers | Low |
| STM32 HAL | C files | `main` | Bindings; structs by pointer; callbacks by *name* (`HAL_UART_RxCpltCallback`), which a top-level `fun` provides | Low to medium |
| STM32 LL | Inline functions | `main` | A shim for each function, or registers in iyi. Little gained | Not worth it |
| Pico SDK | CMake, C and assembly, much inline | `main` | A shim, and the iyi object as a CMake library | Medium |
| ESP-IDF | CMake components, FreeRTOS inside | `app_main`, a task | The iyi object as a component; bindings; Wi-Fi only this way | Medium |
| FreeRTOS | C files, many macros | Tasks | A shim for the macros; see [08](08_BARE_METAL_AND_RTOS.md) | Medium |
| Zephyr | CMake, devicetree, generated macros | `main` | A shim per API; devicetree values reach iyi only through C | High |

ESP-IDF is described by its vendor as CMake-based and covering all its chip series ([overview](https://developer.espressif.com/tags/esp-idf/)), and the Pico SDK as headers, libraries and a build system in one ([README](https://github.com/raspberrypi/pico-sdk)). Both therefore expect to own the build. iyi should be a guest in it.

## Binding generator (PROPOSED)

| Decision | Choice |
|---|---|
| Parser | clang's AST output (`-Xclang -ast-dump=json`), not an own C parser |
| Place | A separate tool, outside the compiler |
| Output | A plain `lib` file that is checked in and read by people |
| Scope | Functions, structs, unions, enums, typedefs, integer macros |
| Not covered | Bitfields, function-like macros: listed at the end of the file, for the shim |
| Check | A generated C file with `_Static_assert` on every size and offset, compiled with the vendor's compiler |

The last row is the important one: layout mistakes are otherwise found by a crashing board.

## Acceptance criteria

- 30 ABI cases (sizes 1 to 24 bytes, mixed fields, floats, variadics, callbacks) agree with clang on ARM soft and hard float and on ilp32.
- An ESP-IDF project with one iyi component builds with `idf.py build` alone.
- Bindings for the parts of the STM32 HAL used by the examples are generated without hand edits, and their static assertions pass.
