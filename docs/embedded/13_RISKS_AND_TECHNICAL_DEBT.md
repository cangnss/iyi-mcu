# 13. Risks and technical debt

Likelihood and effect are judgements: low, medium, high.

## Risks of strategy

| | Risk | Likelihood | Effect | What to do | Sign that it is happening |
|---|---|---|---|---|---|
| S1 | The maintainers do not want embedded targets, or want them only through own back ends | Medium | High | Ask in the first sprint. Keep all work outside the compiler possible. Fallback: emit C ([14](14_ARCHITECTURAL_DECISIONS.md), ADR-1) | No answer, or "later" |
| S2 | The language is young and changes under the work | High | Medium | Pin one compiler commit for each release; move on purpose. 0.23.0 alone refuses things that 0.22.0 took | Breakage at each update |
| S3 | One developer, many chips | High | High | Two chips done well. An owner for each further one | Open issues for chips nobody has |
| S4 | Promising "instead of C" too early | Medium | High | Publish the limits first: static memory, listed chips | Disappointed users |
| S5 | Building compiler parts instead of a usable product | High | Medium | Each phase ends with something a user can run | Months without a release |

## Technical risks

| | Risk | Evidence | Likelihood | Effect | What to do |
|---|---|---|---|---|---|
| T1 | iyi's IR text changes without notice | It is an internal format. Its first line is `; iyi-ir 1` (E12) | High | Medium | Version check; refuse the unknown; tests on pinned and newest sources |
| T2 | The translator changes the meaning of a program | It is code written by hand between two languages | Medium | High | Differential tests against the host; refuse unknown flags instead of dropping them. **The E12 script drops several, `nsw` on `trunc` among them** |
| T3 | wasm32's rules leak into ARM code | Structs by address (E13); shadow stack; `size_t` | High | Medium | Numbers and pointers only until real layouts exist |
| T4 | Hidden allocation | `Class.new` links to `malloc` (E6). A project linked with a C library would *find* a `malloc` and never fail | High | High | Check the object before the link, every time |
| T5 | A task or an interrupt races with other code | `Share` covers iyi's tasks only | High | High | `Interrupts.masked`; document; later a compiler rule |
| T6 | Atomics on Cortex-M0+ | Library call where a store was expected (E5) | Certain with `:monotonic` | Medium | `:not_atomic` for registers; refuse read-modify-write there |
| T7 | Trait calls across modules cost an indirect call | `SPEC.md:53` | UNKNOWN | High for a HAL | Measure early in phase 5 |
| T8 | 64-bit sizes and addresses everywhere | `UInt64` in the runtime's interfaces | Certain | Low to medium | Measure; LLVM folds most of it when constant |
| T9 | Stack overflow is silent | No probe on MCUs; the native back ends' probes assume guard pages | High | High | Stack at the bottom of RAM; MPU region; reports |
| T10 | Large programs behave differently from small ones | Nothing over about 100 lines was tried | Medium | UNKNOWN | A 2,000-line program in phase 1 |
| T11 | No debugger lines | Not tried | High | Medium | Phase 9; say so until then |
| T12 | Hardware differs from the emulator | No hardware was used | High | High | Phase 4's go or no-go |
| T13 | A computed constant reads zero | Set only by `main` (E17) | Certain without care | High: wrong values, no message | The start-up calls `main`; a test with such a constant in the first suite |
| T14 | Splitting 64-bit integers in a native back end | No precedent in the tree | Certain if route C is taken | High | A pass of its own, tested alone |

## Technical debt found while reading

These are observations, not criticism; the self-hosted compiler is some weeks old.

| | Where | Why it matters here |
|---|---|---|
| D1 | `src/compiler/platform/target.iyi:136` | Knows `arm` and `avr` widths although no back end does |
| D2 | `src/compiler/platform/target.iyi:61` | `thumbv7em` is not recognised as ARM; `arm*` loses the architecture version, which is exactly what microcontrollers need |
| D3 | `src/compiler/ir/layout.iyi:77` | Eight bytes unless the family is wasm32: a new 32-bit layout must be added in several places |
| D4 | `src/compiler/native/regalloc_linear.iyi:35` | Fixed width |
| D5 | `src/compiler/backend/backend.iyi:9` | A default-back-end table that is empty and says "llvm" for all, while the compiler has no LLVM. A trace of the transition |
| D6 | `src/iyi/prelude.iyi:11968` | A `flag?(:arm)` branch in a prelude that refuses ARM a few thousand lines earlier |
| D7 | `__crystal_*` names | The compiler asks a freestanding program for `__crystal_raise_overflow` (E12) and names `__crystal_raise_closure_to_c` in a panic (E14). An embedded library would depend on names that will surely change |
| D8 | `src/compiler/lower/primitives.iyi:1110` | Falling back to `malloc` silently is reasonable on a host and wrong on a chip |

## Debt this plan would create

| | | Repaid |
|---|---|---|
| A translator outside the compiler | Two places know the IR | When native back ends or an official export exist |
| A second core library beside `std` | Double upkeep of numbers, strings, collections | By sharing modules that need neither heap nor system. `std/int` is one (E16); how many of the 126 are is UNKNOWN |
| A build tool beside `iyi build` | Two commands to learn | If the project takes boards in |

## Unknowns to settle first

1. The maintainers' answer. 
2. Does a real Cortex-M33 start with this code?
3. What does a trait call cost across modules?
4. Which other modules of `std` compile with `--prelude empty`, as `std/int` does?

Questions 3 and 4 need no hardware.
