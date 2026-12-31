# 02. Compiler architecture for embedded targets

## How a target enters the compiler today (VERIFIED)

| Step | Place |
|---|---|
| A triple is parsed | `src/compiler/platform/target.iyi:15` |
| It implies compile-time flags (`flag?(:linux)`) | `src/compiler/platform/flags.iyi:8` |
| The command refuses one it cannot build | `src/compiler/command/execute.iyi:272` |
| Sizes and alignments | `src/compiler/ir/layout.iyi:56` |
| The C ABI | `src/compiler/lower/c_abi.iyi:97` |
| Description, selector, encoder | `src/compiler/native/targets.iyi:30`, `src/compiler/native/targets.iyi:45`, `src/compiler/native/targets.iyi:57` |
| Hooks of the shared passes | `src/compiler/native/target.iyi:191` and its neighbours |
| Object format | `src/compiler/native/obj/` |
| Linking | `src/compiler/native/driver.iyi:1360` |

A new architecture touches all of these. A new *chip* of a known architecture should touch none of them, and that is the design aim of [05](05_TARGET_AND_PLATFORM_ARCHITECTURE.md).

## Five routes to a microcontroller

| | A. Stay on 0.22.0 | B. Export IR, external LLVM | C. Native back ends in iyi | D. Emit C | E. WebAssembly runtime on the chip |
|---|---|---|---|---|---|
| Shown to work here | Yes, ARM (E1, E2) | Yes, ARM and RV32 (E12) | No | No | On a desktop only |
| Architectures | ARM, AVR | All of LLVM's | One at a time | All with a C compiler | Those with a runtime |
| Fits the project's decision of November 2026 | It is what is being left | The compiler stays free of LLVM; the *build* of a firmware is not | Yes, fully | Partly | Yes |
| Life | Ends: no fixes after 0.23.0 | Depends on the IR's stability | Permanent | Permanent | Permanent |
| Code quality | LLVM | LLVM | To be built; `--release` loses to LLVM on some programs today (`doc/migrating-0.23.0.md:66`) | The C compiler's | Interpreted or AOT |
| Debug information | Exists | Must be carried over | Must be written (ELF32 DWARF) | Through `#line` | Weak |
| Work | None | Small to medium | Large | Medium | Small, but not a C alternative |

**Recommendation (PROPOSED): B now, C later and one architecture at a time, only with the maintainers.** A is useful for study. D is the fallback if exporting IR is refused, since its output is a stable language. E does not serve the vision: it needs a C host program and far more memory.

### Why not C first

The size of the existing back ends gives the scale (lines of iyi, this commit): `native/aarch64` 7,800, `native/amd64` 12,300, `native/wasm` 5,700, without the shared 3,000 of the allocator, the object writers and the linkers.

A 32-bit register machine also needs what no existing back end has:

1. Splitting 64-bit integers into register pairs, with carries, shifts, comparisons, and calls for multiplication and division. wasm32 is 32-bit in its pointers only.
2. Spill slots and canonical values of 32 bits.
3. ELF32, with REL or RELA relocations of ARM or RISC-V.
4. Thumb-2's encodings of two sizes, IT blocks, literal pools and branch ranges.
5. Software floating point, or its library calls, for cores without an FPU.
6. A linker that follows a memory map.

This is months of specialist work before the first LED. Route B gets there in days and leaves the decision open.

### What route B needs to become dependable

| | State |
|---|---|
| An IR output of the released command | NOT IMPLEMENTED. `--emit ir` exists only in the development tool: `src/compiler/tools/compile_native.iyi:183` |
| A triple with a 32-bit layout and a C ABI | NOT IMPLEMENTED. E12 borrowed wasm32's, which passes C structs wrongly (E13) |
| Linear memory rules kept out | wasm32 brings a shadow stack and export attributes. They did not disturb E12; larger programs: UNKNOWN |
| A translator that knows the whole IR | NOT IMPLEMENTED. The script covers the test programs. `src/compiler/backend/llvm/translate.iyi:1` shows the full mapping, 758 lines |
| Debug information | NOT IMPLEMENTED in the text form tried |
| A promise of stability | None. The text carries a version line, `; iyi-ir 1` (VERIFIED in E12's output) |

## The smallest change to the compiler (PROPOSED)

```mermaid
flowchart TD
  subgraph S1 ["Compiler repository"]
    T[platform/target.iyi<br/>thumbv7em, thumbv8m.main, riscv32] --> Y[ir/layout.iyi<br/>two 32-bit layouts]
    Y --> AB[lower/c_abi.iyi<br/>AAPCS, ilp32]
    AB --> EM["command: --emit ir for targets without a native back end"]
  end
  subgraph S2 ["Embedded package, own repository"]
    TR[IR to LLVM IR] --> LL[llc or clang] --> LD[LLD with the chip's memory map] --> FW[ELF, BIN, HEX, UF2]
  end
  EM --> TR
```

1. **Targets as "layout only".** `Target`, `DataLayout.for` and `abi_of` learn `thumbv7em-none-eabi`, `thumbv8m.main-none-eabi` and `riscv32-none-elf`. `native_target?` stays false for them.
2. **`--emit ir` in `iyi build`** for such a target, instead of the refusal. It writes no executable and starts no host tool, so the rule that "the compiler starts no host binary" holds.
3. **`--prelude empty` keeps working**, and is documented as the freestanding entry.

Acceptance: `iyi build --target thumbv7em-none-eabi --emit ir` of the test programs is byte-stable, the translator accepts all of it, and the ABI tests of [10](10_TESTING_AND_BENCHMARK_STRATEGY.md) pass. No existing gate changes its result.

If even this is refused upstream, all of it except correct struct passing can be done outside, as E12 was, by building the development tool from the compiler's sources.

## If native back ends are wanted later

- Order: Thumb-2 for ARMv7-M first (the widest use), RV32IMC second (the simplest instruction set).
- `TargetDesc` can describe both; add the hooks of `target.iyi` for each `isa`.
- Put the 64-bit split in a pass before selection, shared by the two, so that it is tested once.
- Use route B as the oracle, the way the project used LLVM for its first back ends: same program, both ways, same output in an emulator.
- Leave linking to an external linker until the code is right, then extend the own one with regions and scripts.

## Boundaries worth keeping

| Boundary | Rule |
|---|---|
| Compiler and chip | The compiler knows architectures and ABIs. It never knows a chip or a board |
| IR and back end | Everything a chip needs from code (section, alignment, volatile, naked) is an attribute in the IR. The IR has these already: `src/compiler/ir/function.iyi:55`, `src/compiler/ir/inst.iyi:223` |
| Hosted and freestanding | One front end, one optimizer, two runtimes |
