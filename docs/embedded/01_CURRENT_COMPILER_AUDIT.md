# 01. Audit of the current compiler

Commit `510ea8d857`. Line numbers are of that commit.

## Two compilers live in the repository

| | Hosted compiler | Self-hosted compiler |
|---|---|---|
| Source | `src/compiler/iyi/**/*.cr`, written in Crystal | `src/compiler/**/*.iyi`, written in iyi |
| Back end | LLVM | Its own |
| Released as | 0.22.0 and earlier | 0.23.0 (not released at the time of writing) |
| Role now | The oracle the new one is compared with | The compiler |
| End | Deleted in 0.24.0 | |

**VERIFIED**: `Makefile:9`, `doc/migrating-0.23.0.md:3`, `SPEC.md:15947`. Everything below is about the self-hosted compiler unless it says otherwise.

## Pipeline

```mermaid
flowchart TD
  A[parse<br/>syntax/] --> B[declarations<br/>semantic/top_level] --> C[bodies<br/>semantic/main_visitor]
  C --> D[lower to IR<br/>lower/] --> E[verify<br/>ir/verifier] --> F[opt<br/>ir/opt/] --> G[native<br/>native/*/isel, regalloc, encode] --> H[link<br/>native/link/]
```

The phases are named in `src/compiler/PIPELINE.md:10`.

| Part | Where | Finding | Evidence |
|---|---|---|---|
| Lexer, parser, AST | `src/compiler/syntax/` | Knows nothing of targets, except that it takes `asm` | VERIFIED |
| Declarations and types | `src/compiler/semantic/top_level.iyi:9257` | Accepts `lib`, `fun`, `@[Packed]`, `@[Naked]`, `@[NoInline]`, `@[CallConvention]` | VERIFIED |
| Unsafe rule | `SPEC.md:10278` | Raw memory only in a module marked `@[Unsafe("why")]` | VERIFIED |
| IR | `src/compiler/ir/module.iyi:14` | SSA, typed, textual, close to LLVM's. Has volatile, atomics, sections, alignment and inline asm | VERIFIED |
| IR printer and parser | `src/compiler/ir/printer.iyi:10` | Round-trips; the text begins `; iyi-ir 1` | VERIFIED (E12) |
| Data layout | `src/compiler/ir/layout.iyi:73` | Five targets, others refused. One of them (wasm32) has 32-bit pointers | VERIFIED |
| Optimizer | `src/compiler/ir/opt/` | Three tiers: none, default, release. No size tier | VERIFIED: `src/compiler/ir/opt/pipeline.iyi:67` |
| Instruction selection | `src/compiler/native/{amd64,aarch64}/isel.iyi` | One hand-written selector per architecture | VERIFIED |
| Register allocation | `src/compiler/native/regalloc_linear.iyi:3` | Shared by the two register machines | VERIFIED |
| Object files | `src/compiler/native/obj/elf.iyi:3` | ELF64 for x86-64 and AArch64, Mach-O, COFF, wasm | VERIFIED |
| Linker | `src/compiler/native/link/elf_exe.iyi:3` | Writes Linux programs. No linker scripts, no fixed addresses | VERIFIED |

## The questions of the brief

### 1. Can the architecture support bare-metal compilation?

Up to the IR, yes: **VERIFIED** (E10, E12). After it, no: the target list is closed in `src/compiler/native/driver.iyi:1089` and the linker writes only operating-system executables.

### 2. Can a target be introduced without rewriting the front end?

Yes. The back end is chosen by `src/compiler/native/targets.iyi:30` and described by `src/compiler/native/target.iyi:27`, whose comment says that the shared passes "never name a register or a platform directly". WebAssembly shows a back end added beside the register machines (`src/compiler/native/driver.iyi:1098`). **VERIFIED**

### 3. How tightly is the compiler coupled to the hosted runtime?

Loosely, by name. The lowering calls runtime functions such as `__iyi_new`, `__iyi_once` and `__iyi_preempt` when the program has iyi's prelude, and does without them otherwise: `src/compiler/lower/preempt.iyi:43`, `src/compiler/lower/primitives.iyi:1110`. **VERIFIED**

### 4. Can it produce code without operating-system dependencies?

Yes, with `--prelude empty` and a `require` of `primitives.iyi`: the object of E10 has no undefined symbol but those the source names. **VERIFIED** for x86-64, AArch64 and wasm32.

### 5. Which components are reusable as they are?

Lexer, parser, semantic analysis, macros, IR, verifier, optimizer (with a size tier missing), package manager, formatter, language server, test runner's front half. **VERIFIED** by reading; the optimizer and lowering also by E12.

### 6. Which need architectural change?

| Component | Why |
|---|---|
| Register allocator | Spill slots are eight bytes: `src/compiler/native/regalloc_linear.iyi:35` |
| Machine IR | "Integer operations are 64-bit on canonical values": `src/compiler/native/mir.iyi:56` |
| Splitting 64-bit integers | No target needs it today: x86-64, AArch64 and wasm32 all have 64-bit integer instructions. A 32-bit ARM or RISC-V back end does. **NOT IMPLEMENTED** |
| ELF | `CLASS64` only: `src/compiler/native/obj/elf.iyi:25` |
| Linker | No script, no memory regions, no fixed addresses |
| Prelude | Refuses unknown platforms: `src/iyi/prelude.iyi:1883` |

### 7. Are target assumptions spread across the code?

Moderately. 119 `.iyi` files under `src/compiler` name an architecture, 40 of them outside `native/`, `llvm/` and `tools/`, often only in a comment. The places outside `native/` that decide something are few: `src/compiler/lower/c_abi.iyi:97`, `src/compiler/ir/layout.iyi:56`, `src/compiler/platform/target.iyi:131` and `src/compiler/lower/preempt.iyi`. **VERIFIED**

### 8. Does it support several independent target configurations?

By triple, yes. By chip, no: `--mcpu` accepts names but the code is for the least of the architecture (`src/compiler/platform/cpu_names.iyi:2`). There is no configuration object for memory sizes, features or a linker layout. **VERIFIED**

## LLVM: what is left

| | State |
|---|---|
| In 0.22.0 | X86, AArch64, ARM, AVR and WebAssembly are built in: `scripts/build-static-llvm.sh:67`. RISC-V and Xtensa are not |
| In the new compiler's command | None. `--emit llvm-ir` is refused by name: `src/compiler/command/removed.iyi:45` |
| In the tree | A bridge from iyi's IR to LLVM's C API exists for the gates: `src/compiler/backend/llvm/translate.iyi:1`. What becomes of it after 0.24.0 is **UNKNOWN** |

Three things must not be confused:

| | ARM Cortex-M | RV32 | AVR | Xtensa |
|---|---|---|---|---|
| LLVM has a back end | Yes | Yes | Yes | Experimental upstream; Espressif keeps a fork |
| iyi 0.22.0 generates code | VERIFIED | NOT IMPLEMENTED | VERIFIED (object only) | NOT IMPLEMENTED |
| iyi 0.23-dev generates code | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| iyi makes a complete firmware for a chip | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

Building iyi for 64-bit ARM Linux says nothing about any of these.

`pointer_bit_width` still answers for `arm` and `avr` (`src/compiler/platform/target.iyi:136`). This is a trace of the port from the hosted compiler, not support.

## Settings of the back end

| | State |
|---|---|
| Code model | `small` only: `src/compiler/command/removed.iyi:36` |
| Relocation model | Static PIE on Linux; no option |
| Optimization levels | `-O 0`, default, `--release`. Every other level selects the release tier: `src/compiler/command/execute.iyi:267` |
| Section garbage collection | Unused functions are pruned by the compiler; no option for the user. PARTIALLY VERIFIED |

## Experiments

Host: x86-64 Linux, LLVM 18.1.3 tools, QEMU 8.2.2. "0.22" is the released `iyi 0.22.0`. "0.23-dev" is stage one of this commit, built by 0.22.0 with `scripts/stage.sh`; stages two and three were not built, so it is not the compiler a release would contain. `cn` is `src/compiler/tools/compile_native.iyi`, built with it.

| | What was run | Result |
|---|---|---|
| E1 | 0.22: `iyi build --release --cross-compile --prelude mcu --target arm-none-eabi --mcpu cortex-m3`; `mcu.iyi` is a small file over a copy of `primitives.iyi` | Thumb-2 object. Three register writes are three `str` instructions, no runtime call |
| E2 | A thermostat linked with LLD and a linker script, run by `qemu-system-arm -M lm3s6965evb` | Start-up, vector table (from the linker script), SysTick interrupt, serial output and the overflow panic all work. No C and no assembly file |
| E3 | The same program in C (clang 18, overflow checks written with `__builtin_add_overflow`) | Release/`-O3`: iyi 1,024 bytes, C 1,027. Size: iyi `-Oz` 736, `-Os` 800, C `-Os` 680. `.text`+`.data`+`.bss` |
| E4 | 0.22 linked with clang-compiled C on Cortex-M3: small and large structs by value and returned, a variadic call, a callback, C calling iyi with a struct | All correct |
| E5 | 0.22: `IyiAtomic.load/store` with ordering `:not_atomic` and volatile `true` | Plain `ldr`/`str`, repeated accesses kept, on Cortex-M0+ and M4. With `:monotonic` on Cortex-M0+ the store becomes a library call instead |
| E6 | `Class.new` in a program without a heap | Compiles. The object asks for `malloc`. No diagnostic. The same in 0.23-dev IR |
| E7 | `@[Section(...)]`, `@[LinkSection(...)]` | "undefined constant": there is no such annotation |
| E8 | 0.22 `--emit llvm-ir`, triple and layout edited, `llc -march=riscv32` | Runs on `qemu-system-riscv32 -M virt` |
| E9 | 0.23-dev `--target` with six non-supported triples | All refused with the list of six supported ones |
| E10 | 0.23-dev `iyi build --cross-compile --prelude empty` with `require "./primitives"` | Freestanding x86-64 and AArch64 objects. `--prelude mcu` is refused |
| E11 | E5's program through `cn --emit ir` | `volatile load` and `volatile store`, none removed at `--release` |
| E12 | `cn app.iyi --emit ir --release --target wasm32-unknown-unknown`, a 30-line script to LLVM IR, `llc` for `thumbv7m` and `riscv32`, a small C start-up, LLD | The thermostat runs on both emulators; 988 and 1,284 bytes with the C part |
| E13 | A struct passed by value to C, IR for wasm32 | Passed as an address (the wasm32 rule). Wrong for ARM's and RISC-V's C ABI |
| E14 | A proc passed to a C function with `--prelude empty` on 0.23-dev | Panics with a named reason: the program must define `__crystal_raise_closure_to_c` |
| E15 | A default `hello` on 0.23-dev, x86-64 Linux | 320 KB plain, 234 KB release: the size of the hosted runtime |
| E16 | 0.23-dev, `--prelude empty`, `import std/int` | Compiles; bit operations on `UInt32` work |
| E17 | 0.23-dev, `--prelude empty`, a constant `TABLE = 3 &* twice(7)` read by an exported `fun` | The value is stored by `__crystal_main`, not at the first read and not in the image. A program that enters through its own `fun` and never calls `main` **reads 0, without a message** |

Not tried: hardware; Cortex-M0+ firmware end to end; floating-point ABI on ARM; programs of more than about 100 lines; a debugger session.

### The script of E12

It serves the constructs of the test programs and nothing more. It is written down so that the result can be repeated.

```python
"""Research tool: iyi's IR text -> LLVM IR text for a 32-bit bare-metal triple."""
import re, sys
T = {"arm": ("thumbv7m-unknown-none-eabi", "e-m:e-p:32:32-Fi8-i64:64-v128:64:128-a:0:32-n32-S64"),
     "riscv": ("riscv32-unknown-none-elf", "e-m:e-p:32:32-i64:64-n32-S128")}[sys.argv[1]]
out, used = [], {}
for l in sys.stdin.read().split("\n"):
    if l.startswith("target triple"): l = f'target triple = "{T[0]}"'
    elif l.startswith("target datalayout"): l = f'target datalayout = "{T[1]}"'
    l = l.replace("iyicc ", "")
    if re.match(r"(define|declare) ", l):
        l = re.sub(r"\) \[[^\]]*\]( \{)?$", lambda m: ")" + (m.group(1) or ""), l)
    if " = phi " in l: l = re.sub(r"label (%[^ ,\]]+)", r"\1", l)
    m = re.match(r"(\s*(?:%\S+ = )?)(volatile )?(load|store) (.*), align (\d+)(?: atomic (\w+))?$", l)
    if m:
        pre, vol, op, body, al, order = m.groups()
        l = f"{pre}{op} {'atomic ' if order else ''}{vol or ''}{body}{' ' + order if order else ''}, align {al}"
    l = l.replace("\\x", "\\")  # a name's escapes
    def intrinsic(m):
        name = m.group(1)
        t = name.rsplit(".", 1)[1]
        used.setdefault(name, None)
        ty = "{ %s, i1 }" % t if "with.overflow" in name else t if "expect" in name else "void"
        args = [a.split(" ")[0] for a in re.split(r", (?=[ip]\w* )", m.group(2)[1:-1])]
        used[name] = f"declare {ty} @{name}({', '.join(args)})"
        return f"call {ty} @{name}{m.group(2)}"
    l = re.sub(r"intrinsic (llvm\.[\w.]+)(\(.*\))", intrinsic, l)
    l = re.sub(r"^(\s+(?:%\S+ = )?call .*\)) \[[^\]]*\]$", r"\1", l)
    l = re.sub(r"= trunc (?:nuw |nsw )+", "= trunc ", l)  # newer than LLVM 18
    out.append(l)
print("\n".join(out + list(used.values())))
```
