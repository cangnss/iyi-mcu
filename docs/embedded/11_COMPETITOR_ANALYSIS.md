# 11. Other languages, and what to learn from them

Facts about other projects were read from their own pages in December 2026, some of them as stored copies. Where no source is linked, the statement is common knowledge of the field and was not checked again.

## Side by side

| | C / C++ | Rust | Zig | Ada/SPARK | Embedded Swift | TinyGo | iyi today |
|---|---|---|---|---|---|---|---|
| Back end | GCC, LLVM, vendor compilers | LLVM | LLVM, and its own | GCC, LLVM | LLVM | LLVM | Own; no MCU |
| Bare Cortex-M | Everywhere | Tier 2 | Yes | Yes | Yes | Yes | 0.22, unsupported |
| Bare RV32 | Everywhere | Tier 2 for imc and imac | Yes | Yes | Yes | Yes | Experiment |
| Memory | Manual | Ownership | Manual, explicit allocators | Static, pools, manual | Reference counting; a mode without allocation | Collector, or none | Collector; none in the experiment |
| Runtime when embedded | Start-up only | `core`, none | None | Light, Light-Tasking, Embedded | A small one | Scheduler and collector, both optional | None |
| Errors | Codes; exceptions usually off | `Result` | Error unions | Exceptions, restricted | Typed throws | Values | Values in unions |
| Overflow | Undefined or silent | Panics in debug, wraps in release | Checked in safe modes | Checked | Traps | Wraps | Panics, always |
| Calls C | Itself | Bindings by bindgen | Reads headers | Hand-written or generated | Reads headers | CGo subset | By hand |
| Maturity here | The standard | Production | In use, language still changing | Certified use for decades | Young | Hobby to small products | None |

Sources: [Rust's platform list](https://doc.rust-lang.org/rustc/platform-support.html) and [RV32 page](https://doc.rust-lang.org/rustc/platform-support/riscv32-unknown-none-elf.html); [Zig 0.15.1](https://ziglang.org/download/0.15.1/release-notes.html); [GNAT run-times](https://docs.adacore.com/gnat_ugx-docs/html/gnat_ugx/gnat_ugx/gnat_runtimes.html); [Embedded Swift](https://swift.org/get-started/embedded/) and its [status as of Swift 6.2.3](https://sources.debian.org/src/swiftlang/6.2.3-1/swift/docs/EmbeddedSwift/EmbeddedSwiftStatus.md), and [what 6.4 adds](https://swift.org/blog/embedded-swift-improvements-coming-in-swift-6.4/); [TinyGo options](https://tinygo.org/docs/reference/usage/important-options/).

## What to take from each

### C and C++: the ecosystem is the product

Vendors ship C. Errata workarounds, certified stacks and radio drivers are C. **Idea for iyi:** be a good guest first. An iyi object in a C project is useful years before a complete iyi HAL is.

### Rust: three layers, and targets without promises of more

- `core` without an operating system, `alloc` with an allocator, `std` with everything. A library says which it needs. **Idea:** iyi's `core` and optional allocator, with the same visibility ([04](04_MEMORY_AND_RUNTIME_MODEL.md)).
- Tiers: "guaranteed to build" is something other than "guaranteed to work". **Idea:** publish such a table for iyi from the first day.
- `embedded-hal`: small traits, separate from every chip. **Idea:** taken over in [06](06_HARDWARE_ABSTRACTION_LAYER.md), but only after two chips.
- RV32IMC is built with *forced atomics*, so that plain loads and stores serve on a single core. **Idea:** the same option was necessary in E8 and E12; it should be the rule for such targets.
- Not to take: ownership. It is Rust's answer to memory without a collector and cannot be added to iyi as a feature.

### Zig: own back ends without giving LLVM up too early

Zig is the nearest comparison with iyi's present course: it writes its own back ends for fast builds. Release 0.15.1 made its own x86 back end the default for *debug* builds, with AArch64 in progress, while LLVM remained for the rest, microcontrollers among it. The 0.16.0 notes (read through a news site, not at the source) mention targets that need Zig's **C back end** or a foreign LLVM.

**Idea:** a project can own its toolchain for the systems it tests and still leave a door open for others. That door is what these documents ask of iyi. Two forms of it exist in Zig, LLVM and emitted C, and both are in the comparison of [02](02_COMPILER_ARCHITECTURE.md).

Also from Zig: allocators are arguments, so that a reader sees which code allocates. iyi's `Class.new` hides it, which is why refusal at compile time is asked for.

### Ada/SPARK: profiles as a contract

GNAT offers four run-times, from Light (no tasking, for certification and small memory) to Standard, and provides Light ones for each Cortex-M core by name. The restrictions are checked by the compiler. **Idea:** a profile is not a smaller library, it is a list of things the compiler *refuses*. This is proposal P3.

SPARK proves the absence of run-time errors. Nothing comparable is in reach; iyi should not advertise "safe" for critical systems.

### Embedded Swift: a hosted language made small

The closest precedent for the language side: classes, a runtime, generics, and a subset for firmware. It began by dropping what needs run-time metadata, specialises generics, and has a mode in which allocation is an error. The subset grows: Swift 6.4 brings back `any` types that earlier versions refused. The status page shipped with Swift 6.2.3 still called it experimental, after years of work by a company. **Ideas:** the subset is defined by what is refused; generics are specialised across modules (iyi passes dictionaries across modules, see [05](05_TARGET_AND_PLATFORM_ARCHITECTURE.md)); examples come as complete projects for real boards. And a warning about time.

### TinyGo: a second compiler for a small place

TinyGo is a separate compiler that uses Go's own front end and LLVM. It has `-gc=none`, which turns every allocation into a link error, and it recommends that only for finding them. **Ideas:** the split between language project and embedded project worked, and is ADR-2's model; its board files are data; it shows that a pleasant language with fewer guarantees wins hobbyists, who are iyi's first users here too. Link errors for allocations are the weak form of P3.

## Where iyi could be better, honestly

| Claim | Standing |
|---|---|
| Overflow is caught in release builds | VERIFIED here. C, C++ and Go do not, Rust not by default in release |
| Errors are values that the compiler makes you look at | True of the language; also of Rust and Zig |
| Reads like Ruby | True; a matter of taste, and a reason for newcomers |
| Small firmware | One small program says so |
| Faster to learn than Rust | Plausible, unmeasured |
| Safe without a collector | **False.** See [04](04_MEMORY_AND_RUNTIME_MODEL.md) |

The place to aim at is between MicroPython and Rust: compiled, checked, pleasant, for people who write firmware with static memory. It is not "instead of C everywhere".
