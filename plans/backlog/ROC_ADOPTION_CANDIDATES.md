# What to take from Roc: adoption candidates checked against the tree

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** RO28 landed in v0.2.92 (a `_` variant name or payload label is E0409, #2631). Fourteen candidates are open: RO1, RO2, RO3, RO6, RO10, RO13, RO14, RO16, RO17, RO19, RO22, RO23, RO26 and RO29. F2, F3 and F5 are measurements on v0.2.89.

> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change.

**Status:** BACKLOG — research (Fable, 2026-12-16); nothing here is adopted until the maintainer decides each item. Written at the maintainer's request (a language-lessons study of Roc). Intended path: `plans/backlog/ROC_ADOPTION_CANDIDATES.md`.

The Roc member of the candidate catalogues
([`RUST_ADOPTION_CANDIDATES.md`](../archive/RUST_ADOPTION_CANDIDATES.md),
[`ZIG_ADOPTION_CANDIDATES.md`](../archive/ZIG_ADOPTION_CANDIDATES.md),
[`KOTLIN_ADOPTION_CANDIDATES.md`](KOTLIN_ADOPTION_CANDIDATES.md)), with the same
filter (§0 of the Rust document) and the same discipline: every idea ends with
a verdict and a slot, and the catalogue is pull-only (`plans/README.md`).
It does not repeat today's gap audit ([`LANGUAGE_FEATURE_CANDIDATES.md`](LANGUAGE_FEATURE_CANDIDATES.md) §8, N1 to N16); where a Roc idea is one of
those, the row says "rider on N*x*". *Judgment* marks an assessment.

**Sources and their limits.** The Roc claims were read on 2026-12-16 from
roc-lang.org and from Richard Feldman's release post; the list is at the end.
Three limits:

- **Roc 0.1.0 was released on 2026-11-30, from a compiler rewritten from
  scratch in 2025.** Older talks and posts describe a different language:
  abilities, `Task`, `!` as an await suffix. This study uses what the 0.1.0
  pages say. Anything about Roc's history or internals that those pages do not
  state is marked *(from memory)*.
- The release post's charts were read as extracted text, without chart titles.
  Where a number depends on which chart it came from, the row says so.
- No Roc program was compiled and no talk was watched.

Every "Yo today" claim was checked on `integ-v0290-final` at `92858b5c8` (the
v0.2.90 release candidate) by reading the tree. A claim marked **measured**
comes from a `yo check` probe (`p0` to `p12`, 21 files in `/tmp/fable-roc/probes/`,
not in any repository; `p3a` is `p3/app/a.yo`) run with the binary of `integ-v0290-g1` (`75fb98bd8`,
reports `yo 0.2.89`) and that tree's `std`. Timings were also taken with the
released v0.2.89. A claim marked *(verify)* was not run to ground.

## 0. The verdict

- **Roc 0.1.0 and Yo agree on more than a pure functional language and a
  systems language should.** Both have errors as values with a propagation
  form and no exceptions, a crash that nothing catches, effects that show at
  the call, immutable bindings, no shadowing, one formatter with no options,
  tests beside the code and dependencies pinned by content hash (§2).
- **Where they differ, Yo's side is a recorded decision and Roc's experience
  does not overturn it** (§3): nominal traits with contracts, unique ownership,
  declared error enums, written signatures.
- **Roc is ahead in kind in one place: exclusivity.** A Roc package cannot do
  I/O, call foreign code or get memory except through its platform. Yo's `Io`
  value is finer (it is handed function by function, where Roc's platform
  covers the whole program), but any module of any dependency can still go
  around it through four doors: the ambient table, `unsafe` and FFI, starting a
  thread, and `Io.native()`. Yo already declares the parts of a platform at the
  root (`global_allocator`, and `global_io` once EX-3 lands). RO1 and RO2 close
  the doors with them.
- **Roc is ahead in degree in one place: the time from an edit to a verdict.**
  Roc's release post reports a 66,168-line project checked cold in under a
  second. **Measured** today, the released `yo` takes 4.1 s of CPU to check an
  empty `main` and 13 s to check a 16-line program that imports `std/assert`
  (RO16).
- **"Always runs" is rejected** (§6). A test run that passes while part of the
  program does not type-check is the false green the agent-only position bans.
- **32 ideas, one row each** (§4): 8 adopt (one of them in part), 4
  investigate, 2 riders on the gap audit's N2 and N5, 2 already matched, 16
  rejected.

The ranked top five (§8 has the order and the small fillers):

| # | Candidate | Why it ranks here | Slot |
| --- | --- | --- | --- |
| 1 | **RO16.** A latency budget in Roc's four scenarios, with the one-shot floor as its first row | The pack tells a model to run `yo check` after every edit, and each run pays 4 to 13 s before it reads the user's file. It is a script and a ratchet, with no surface | measure now; the fix is FL-1, 0.3.x |
| 2 | **RO1.** A dependency is sealed by default | The Roc guarantee, per package: what a dependency can do is what it is handed. SG-2 plans the list with "default: all"; default-deny is what makes an install reviewable. Decide it with N2, before a registry exists | 0.3.x (stage A3) |
| 3 | **RO2.** A restricted `Io` declared as `global_io` | Joins the audit's N7 to EX-3's root declaration. A thread is handed what the root's factory answers, so the thread door closes with no new rule | 0.3.3 to 0.3.4, with GI |
| 4 | **RO13.** `pure` as a computed verdict in the effects report | One more answer from the walk SG-1 already plans. Three planned items need it: CTFE promotion (C4), the discarded-pure-call lint (K5) and the verifier's frame for an uncontracted callee | 0.3.x (stage A2) |
| 5 | **RO23.** A recording `Io` and a replaying one | A failure report becomes a file a model can run. It is one decorator pair over `IoOps` | 0.3.4 to 0.4, after EX-3 |

## 1. Roc as of 0.1.0

A reader whose picture of Roc is from 2023 will find these different (all
**read** on 2026-12-16):

- **Effects are direct calls.** "Unlike the former Task-based design, current
  Roc code calls effectful functions directly." An effectful function's name
  ends in `!` and its type uses `=>`; a pure function cannot call one. "The
  compiler infers effectfulness and checks annotations."
- **Abilities are not in the reference.** Ad hoc polymorphism is "static
  dispatch": a `where [a.to_str : a -> Str]` clause lists methods. "These
  aren't interfaces or traits that a type 'implements.'" And "dynamic dispatch
  is unsupported by design".
- **Imperative forms exist**: `for`, `while`, `break`, `return`, and
  `var $count` for a local that is reassigned. They stay inside one function,
  so the function is still pure.
- **Types**: `Name := …` is nominal, `Name :: …` is opaque, and a type's
  methods sit in a `.{ … }` block after it. A file that defines one type is a
  "type module".
- **The compiler** was rewritten from scratch in 2025 and is written in Zig
  (the FAQ gives the reason: "The best tool for that job is a language other
  than Roc").

The tutorial's file-reading example, shortened (the hash, one name and the
printed text):

```roc
app [main!] { cli: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8Y….tar.zst" }

import cli.Stdout
import cli.File
import cli.Path

main! = |args| {
    filename = args.first()?
    reader = File.open_reader!(Path.from_os_str(filename))?
    line = reader.read_line!()?
    Stdout.line!("First line: ${line}")
}
```

## 2. Where Yo and Roc already agree

Listed so nobody proposes it again.

| Roc 0.1.0 | Yo today | Where |
| --- | --- | --- |
| No exceptions. A failure is a `Try(ok, err)` value, and `x?` returns the `Err` from the current function | `Result(T, E)`; `try(expr)`; a function leaves only through its own `return` | `ERRORS_AS_VALUES.no-handlers`, `ERRORS_AS_VALUES.try`; `docs/en-US/ERROR_HANDLING.md` |
| `x ? f` maps the error before returning it | `try(x.map_err(e => …))`; E0935 prints this form and the `From` line (**measured**, `p7`) | `docs/en-US/ERROR_HANDLING.md`, "Propagating with `try`" |
| `crash` ends the program and nothing catches it. Integer overflow and division by zero crash; `plus_try` returns an `Err` | `panic` and `never`; traps at every `-O`; `checked_*` | `SAFE_MODE.traps` |
| `crash "TODO …"` as a marker | `todo()`: adopted, not built | `RUST_ADOPTION_CANDIDATES.md` L4; the gap audit's N4 |
| An effect shows at the call (`File.exists!(p)`) | An event-loop effect is the `io` argument at the call; a write is `&mut` at the call | `docs/en-US/CAPABILITIES.md`; `VALUES_AND_OWNERSHIP.33` |
| Top-level values are evaluated at compile time, and a crash there is a compile error | `::` bindings and comptime functions; a panic reached by CTFE is a compile error | `docs/en-US/CTFE.md`; `COMPTIME_METAPROGRAMMING_AUDIT.md` §1 |
| `import "foo.txt" as s : Str` embeds a file | `embed_file`, `comptime_read_file` | `docs/en-US/CTFE.md:148` |
| Definitions are constant; `var` marks a reassigned local; shadowing is a warning | Bindings are immutable unless `mut(x)` (E0917); shadowing is an error | `VALUES_AND_OWNERSHIP.47`; `docs/en-US/SYNTAX.md`, "No variable shadowing" |
| Nominal types with methods in a block; operators call methods (`plus`, `is_eq`) on operands of one type; a number literal takes its type from where it is used | `struct`, `enum`, `newtype` and `impl`; operator traits; integer types never mix; a literal is typed by its slot | `pack/context.md` |
| Opaque types (`::`): other modules cannot build or take apart the value | A `_` field makes a type neither constructible nor destructurable outside its module (**measured**, `p3b` clean, `p3c` E0405) | `MEMBER_VISIBILITY.underscore-private` |
| Closed structural records; a structural value becomes a nominal one where one is expected | A record value flows into an unnamed `struct(x : i32, y : i32)` parameter and into a named struct's; a named struct flows into the unnamed one; two named structs of one shape do not mix (**measured**: `p1a`, `p1d`, `p1b` clean; `p1c` E0601) | `BRACE_BLOCKS.record-dot`; `plans/reference/TYPE_IDENTITY.md` |
| A nominal type opts into compiler-derived `is_eq`, `to_hash` and encoders | `derive(T, Eq(T), Hash, …)` over seven traits | `REMOVE_MACROS.D7` |
| A method called on a type variable with no declared interface (the `where` clause is inferred when the annotation is left off) | `duck(T)` (**measured**: `p5` checks; `p5b` is E0610 at the instantiation, with a note naming it) | `docs/en-US/FUNCTIONS.md:277`; `GENERIC_CONTRACT_MODEL.md` |
| Static dispatch is compiled per type, with no method table | `Impl(Tr)` and bounded generics are specialized per type | `docs/en-US/TRAIT_OBJECTS.md` |
| `expect` at top level of any file is a test; `roc test` | `test("name", { … })` in any file; `yo test`, `--json` | `docs/en-US/TESTING.md` |
| `roc fmt` has no options | `yo fmt` is canonical | `AGENTS.fmt-gate-scope` |
| A dependency is a URL that contains its content hash, checked on download | `yo.lock` integrity and the content-addressed store | `AGENTS.md`, "Common pitfalls" |
| The host supplies `malloc` and `free` | The root binds `global_allocator` to a `GlobalAlloc` value, called directly | `docs/en-US/EXPLICIT_ALLOCATORS.md:555`; `src/main.yo` |
| The platform chooses how effects are implemented and scheduled | `Io` is `{ ctx, vtable }`; user executors and a root `global_io` are planned | `USER_DEFINED_IO_EXECUTORS.X7` |
| Simulated I/O (planned) | `std/io/sim` and `yo test --io sim` (planned, EX-3) | `USER_DEFINED_IO_EXECUTORS.md` §11, §16.5 |
| The application is a library the host calls | `StaticLibrary`, `SharedLibrary`, `export(...)`; informal, nothing promised | `plans/backlog/STABLE_C_ABI.md`; `docs/en-US/WASM.md` |

## 3. Where Yo deliberately differs

The last column says whether Roc's experience is a reason to reopen the
decision. None is.

| Roc | Yo | Decision | Reopen? |
| --- | --- | --- | --- |
| One platform per program. Inside the application every effectful function may call every primitive the platform exposes | A capability value per function: a body cannot reach an `Io` it was not handed | `docs/en-US/CAPABILITIES.md`; `plans/reference/IO_INTERFACE_AND_STD_RUNTIME.md` | No. Take the exclusivity, not the granularity (RO1, RO2) |
| Every effect is marked: printing, the clock and a random number make a function effectful | A closed ambient table of twelve operations takes no capability | `AGENT_ONLY_POSITION.md` §3.3 (the SG ruling); EFFECT_TS FX6 | No. RO13 reports what the table hides |
| Effectful functions are coloured: `f!` and `=>` | No colouring; a future's type has no effect row | `MEMORY_SAFETY.no-unsafe-fn`; `ERRORS_AS_VALUES.future-no-row` | No (RO12) |
| Error types are structural tag unions that each `?` widens, and the signature may be inferred | A declared error enum, with written `From` impls in one statement | `ERRORS_AS_VALUES.error-types`; `VERDICTS-103` | No (RO9); the exact set is worth having as a report (RO10) |
| No `Option`: absence is a tag in a `Try` | `Option(T)` for absence, `Result` for failure | `YO_DESIGN.error-style` | No |
| Structural method constraints; no traits; no dynamic dispatch | Nominal traits whose members carry contracts; `Dyn(Tr)` | `GENERIC_CONTRACT_MODEL.md`; `VALUES_AND_OWNERSHIP.44` | No (RO25) |
| Reference counting everywhere, with in-place mutation when a value is unique | Unique owners; the compiler counts nothing; `Rc` and `Arc` are spelled | `VERDICTS-70`; `VALUES_AND_OWNERSHIP.2`, `.16`, `.46`; `STRING_VALUE_SEMANTICS.string-value` | No (RO30) |
| A cycle cannot be built | A strong cycle leaks; back edges are `Weak` | `VALUES_AND_OWNERSHIP.48` | No |
| Complete inference; annotations are optional | Every function writes its signature and, from S6c, its spec | `yo-syntax.instructions.md`, "Functions"; DEFAULT_ON_VERIFICATION D11a | No (RO31) |
| Open records, optional fields, `{ ..r, x }` | Closed (**measured**, `p6`: E0605); no spread (E0012) | `RUST_ADOPTION_CANDIDATES.L5` | No (RO27) |
| The host's `malloc` can silently place a request's allocations in an arena | Placement is an explicit `alloc` argument; there is no allocation scope | `ALLOCATOR_PLACEMENT.global-default` | No (RO5) |
| Inline `expect` continues after a failure and is removed by `--opt=speed` | An assert stops; a check is erased only when it is proved | `SAFE_MODE.traps`; `DEFAULT_ON_VERIFICATION.D14` | No (RO21) |
| A program with compile errors runs | One error, and nothing runs | `ERROR_DIAGNOSTICS_OVERHAUL.md` §10 | No (§6) |
| Dependencies are named in the source file's header | Dependencies are in `yo.toml` | `BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.deps-in-manifest` | No (RO8) |
| The compiler is written in Zig, not in Roc | The compiler is written in Yo | `plans/archive/BOOTSTRAPPING.md` | No, but it is why RO16 costs Yo more (§7) |
| Its own linker; hot reloading | C11 through a system C compiler | `plans/ROADMAP.md`, "Non-goals" | No (RO7, RO24) |

## 4. The ideas, one row each

Slots: "0.3.x" is v0.3.1 or later in the 0.3 series; the language is
never frozen (`AGENTS.never-freeze`), so a slot is an order of work. A1 to A4 are the stages of
`AGENT_ONLY_POSITION.md` §7.

### 4.1 Platform and application

| Id | What it is in Roc | Yo today | Fit for agent-written, verified code | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| RO1 | **Exclusive authority.** A package reaches I/O, foreign code and memory only through its platform: "There are no escape hatches that a malicious program could use" | `io : Io` per function, and four doors around it, open to any module of any dependency: the ambient table (`docs/en-US/CAPABILITIES.md`), `unsafe` and FFI, `Thread(T).spawn` (its body is handed a fresh `Io`), `Io.native()`. SG-2 plans a per-package allow list for ambient kinds with "default: all" (`AGENT_ONLY_POSITION.md` §3.3). The unsafe ratchet is the package's own file (`VERDICTS-112`, lines 101 to 103) | High. A model installs packages it did not write; "what may this dependency do" becomes a fact of the build | S to M on SG-1 and UA-B: one manifest key over analyses that are already planned. Risk: a line per dependency, and a wrapper package needs most kinds | **Adopt**, as an amendment to SG-2: a dependency is sealed unless its consumer lists more (§5.1) | 0.3.x (A3), before the registry |
| RO2 | **A platform that restricts.** A "safe scripting" platform prompts before file I/O; a browser platform exposes no file API | N7 (a restricted `Io`) is a decorator and leaves the thread door open. X7 (`global_io`, target v0.3.3) lets the root choose the `Io` that `main`, a thread, a pool task and a test body are handed. Nothing joins the two. `std/io` holds `bufio.yo`, `index.yo` and `stdio.yo` | High. Run a downloaded or agent-written program under a policy without reading it | S on EX-3 and GI, std only. It governs the operation entries (files, sockets, processes, timers), not the ambient table and not `unsafe` | **Adopt**, as GI's second acceptance example beside `sim` (§5.2) | 0.3.3 to 0.3.4 |
| RO3 | **Hosts in other languages.** The application is a library. The host (Zig, Rust, C, Go) owns `main`, implements each `hosted` function and the allocator; `roc glue` writes the host's bindings; only closed types cross the boundary | A Yo library is callable from C and JavaScript informally (`STABLE_C_ABI.md`, `docs/en-US/WASM.md`). It always uses the C heap (E0960), a root that declares another heap cannot link it (E0966), and `global_io` in a library build is planned as an error (EX §16.5). No host can hand a Yo library its `Io` or its heap | Medium: plugins, wasm, a C program adopting Yo in pieces. Low for the compiler itself | L. It needs STABLE_C_ABI (the header, the layout marker), an `extern` heap (option (a) of `issues/retired/2026-12-09-does-a-yo-library-share-the-heap-of-the-program-that-links-it.md`) and `IoVTable` as a stable struct. Risk: it freezes `IoVTable`'s 6 executor entries and 43 operation and watch entries | **Investigate**, when STABLE_C_ABI is scheduled | 0.4 or later |
| RO4 | **The standard library has no I/O.** Every primitive comes from the platform | std is the I/O library, over `IoVTable`; the ambient rows call the C library directly | Low. It would split std by platform; the `Io` table is already the seam | L, and it reverses the SG ruling | **Reject** | — |
| RO5 | **Memory tailored by the host.** A web server's `malloc` bumps into the request's arena and its `free` does nothing | `global_allocator` at the root; `std/heap` has `arena`, `fixed-buffer`, `pool`, `tlsf`, `debug`, `failing`, `logging`; placement is an `alloc` argument | Medium, and served by the explicit form | The implicit form is an allocation scope, which was deleted on purpose. A Yo value can also outlive the request (a module variable, a channel), which Roc's host can rule out and Yo's cannot | **Reject** the implicit form | — |
| RO6 | **The platform decides what a crash does**: exit, or answer 500 and take the next request | `__yo_panic` prints and aborts. Z16 (a handler called before the abort) is adopted as small and not built | Low to medium. A server wants a log line; recovery would be a second kind of exit | Recovery needs unwinding or a process per request | **Reject** recovery. Rider on Z16: declare the handler at the root, as the heap is, instead of setting it at run time | Z16's |
| RO7 | **A hermetic link.** "Linking takes nothing from a toolchain installed on the machine running the build"; link inputs must stay inside the platform's directory | Yo emits C11 and needs one of `cc`, `gcc`, `clang`, `zig`, `emcc`. NO_LIBC removes the C library, not the C compiler | Medium for reproducible builds; an agent's box has a C compiler | A linker and a backend are non-goals | **Reject** the linker. The confinement rule joins RO1 | — |
| RO8 | **A single-file application.** The header names the platform and packages by URL and hash | `yo.toml` and `yo.lock` | Low | A second place to declare dependencies | **Reject**; the hashing already matches | — |

### 4.2 Errors and effects

| Id | What it is in Roc | Yo today | Fit for agent-written, verified code | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| RO9 | **Error sets are structural tag unions.** Each `?` adds its errors to the function's set, and the annotation may be left to inference | A declared enum per layer and one `impl` statement listing its `From`s; E0935 prints the missing line (**measured**, `p7`) | Mixed. For: exact sets, no wrapper types. Against: it needs anonymous sum types and computed signatures, and a contract names variants, so the type has to be written anyway. Roc's own reference lists the friction: a `Try` already held cannot widen, and only closed unions cross the host boundary | L (the type system) | **Reject**, as `EFFECT_TS_ADOPTION_CANDIDATES.md` §5 and `ZIG_ADOPTION_CANDIDATES.md` §4 did. Roc adds no new argument | — |
| RO10 | **Exact error sets**, as a fact without the type: a caller knows which errors can reach it, and a `match` carries no impossible arm | `Result(T, IoError)` names the enum, not the variants a function can return. `yo effects` reports `fallible` and nothing finer | Medium to high. A model writes arms for variants that cannot occur, or `_ =>`, which hides the one that can. `yo diff` (FL-3) could say "can now fail with `.Timeout`" | M: a walk over bodies for the variants built and passed on, as SG-1 walks for ambient kinds. A may-analysis; a `Dyn` or FFI callee answers "any" | **Investigate**, after SG-1 | later (0.4) |
| RO11 | `x ? f`, `x ? Tag`, `x ?? default` | `try(x.map_err(e => …))` (**measured**), `unwrap_or` | — | A second spelling of each; the operator set is closed (`OPERATOR_SET_AND_PRECEDENCE.closed-set`) | **Reject**; already matched. *`x ?? default` alone was reopened on 2026-12-24: [`COALESCING_OPERATOR`](COALESCING_OPERATOR.md)* | — |
| RO12 | **Effectful functions are named `f!` and typed `=>`**, enforced by the compiler | The `io` argument at the call | Low. The call already shows an event-loop effect; a suffix would also have to mark `println` | Function colouring; `!` is the prefix operator | **Reject** | — |
| RO13 | **Purity inference.** One inferred bit: pure or effectful. Pure code may run at compile time, be memoized, be reordered | No purity fact. A function with no `Io` may print, read the clock or the environment, draw a random number and write a module variable. The parts exist: mutation summaries (`src/evaluator/effects/mutation-summary.yo`), the ambient table, SG-1's planned report over bodies, `logic(...)` for spec-only functions | High. "Pure" is the strongest fact a reviewing model can be handed, and three planned items need it (§5.3) | S on SG-1: one more verdict from the same walk. Report only: no marker in a signature | **Adopt**, as a rider on SG-1 | 0.3.x (A2) |
| RO14 | **A literal checked by its own parser at compile time.** `Regex.compile("…")` on a constant runs under `roc check`; a type's `from_quote` accepts or refuses a string literal | A hand-written comptime checker works (**measured**, `p4`; `method("PATCH")` is E0002). std's parsers cannot run at compile time: a plain function is not evaluated there (`p11`, `p12`: E1101, `<unknown: bool>`), and `Regex.new("a+b").is_ok()` in a `::` binding is "Expected compile-time value" (`p9`). C4 would widen promotion; CTFE refuses allocation | High. A literal that cannot fail still returns a `Result`, and after VERDICTS-112 an `unwrap` on it owes a `requires` nobody can prove | The diagnostic fix is S. The std part needs C4 and allocation in CTFE: L. Risk: two parsers per type if written by hand | **Adopt** the diagnostic fix; **investigate** the rest with C4 (§5.4) | fix 0.3.x; rest 0.4 |
| RO15 | `crash` only; overflow crashes; `plus_try` | `panic`, traps, `checked_*` | — | — | Matches | — |

### 4.3 Compiler and tooling

| Id | What it is in Roc | Yo today | Fit for agent-written, verified code | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| RO16 | **Latency as a design number.** Builds should "almost always complete in under 1 second", ideally in 100 ms. The release post gives each project's time cold, warm, after the root changed and after a heavily imported module changed | No published budget. **Measured** with the released v0.2.89: an empty `main` checks in 4.1 s of user CPU and 161 MB; a 16-line program that imports `std/assert` in 13.0 to 13.7 s and 230 MB. `check ./src` is 261 to 284 s and a resident `--watch` leaf edit 2.75 s (`AGENT_ONLY_POSITION.md` §2). FL-1's target is "a leaf edit in `src/` under 5 s". Reuse across processes is deferred (`plans/reference/INCREMENTAL_COMPILATION.md`) | High. The pack says "run after EVERY edit", and every run pays the floor first | S for the harness and the ratchet; the fix is FL-1 (M to L). Risk: wall time on a shared box, so count user CPU or instructions | **Adopt** the four scenarios as FL-1's gate, with the small-file floor as the first row (§5.5) | measure now; build 0.3.x |
| RO17 | **Friendly errors**, in Elm's line: each type in a mismatch is named by its role ("The first branch is … But the previous branch results in …") | Coded, JSON, repairs, `yo explain`: ahead of Roc for a machine reader. But E0601 on a body that does not match its declared result reads `Cannot unify incompatible types: "i32" and "bool"`, with `labels: []` (**measured**, `p2a`) | Medium. The role is what tells a model which side to change | S per message, plus goldens | **Adopt** for E0601: say which type is the declared result and which the body's, and label the declaration | 0.3.x |
| RO18 | **"Always runs."** A program with compile errors runs, and crashes if it reaches one | One error, and nothing runs. An unused function with a type error fails `check` (**measured**, `p2a`, `p2b`) | Negative (§6) | — | **Reject** | — |
| RO19 | The half of RO18 worth having: **the checker keeps going** and reports every independent error | One error per run (**measured**, `p8`: three broken functions, one report). `ERROR_DIAGNOSTICS_OVERHAUL.md` §10 keeps it a non-goal: "Revisit only if agent-iteration data shows batching pays" | Medium to high while a run costs 13 to 280 s; low once FL-1 answers in seconds | M: continue past a failed `::` definition, mark its dependents, cap the count. Risk: cascades, which principle 4 of that plan exists to prevent | **Investigate**: take the datum from TD-1's logs, the number of consecutive failed checks whose errors sit in different definitions | measure in 0.3.x |
| RO20 | A top-level `expect` is a test; a failure shows its source and values; the doc comment before it is its description | `test("name", { … })`; `assert` reports its site (`std/assert.yo`, `loc ?= caller_location()`); operand values are K4's second half | — | — | Matches; K4 owns the rest | — |
| RO21 | **Inline `expect`.** A failed one is reported and execution continues; all are removed at `--opt=speed` | `assert` stops; `requires` and `ensures` run as asserts and are erased only when proved | Negative. Code after a failed assumption runs on a state its author called impossible, and a release build that drops unproved checks is what D14 refuses | — | **Reject** | — |
| RO22 | **`dbg expr`** prints the expression, its value and its site; it is legal in pure code and at compile time | None in `std/` (grep). `comptime_print` at compile time; otherwise `println` with a hand-written label | Medium. Print debugging is what a model does between checks, and `AGENTS.md` lists "debug leftovers" as a review duty a gate could do | S: `dbg(&x)` in `std/fmt` over `Debug` and `caller_location()`, and `yo check --deny dbg` in the gates, as L4 plans `--deny todo`. It needs N5's `Debug` coverage first, or it fails on the first `Option` | **Adopt**, after N5's containers | 0.3.x |
| RO23 | Planned: **simulated I/O** and **"reproduction replays"**, a recorded run replayed as a deterministic test | EX-3 plans `std/io/sim` and `yo test --io sim`. Its decorator kinds are virtual time, a scripted peer, fault injection and tracing (`USER_DEFINED_IO_EXECUTORS.md` §3). No recorder in any plan (grep) | High. A failure report becomes a file a model can run | M on EX-3, std only. Limit: the clock, random numbers and the environment are ambient, so a replay is exact only for a program RO13 reports free of them | **Investigate**, as an EX-3 rider (§5.6) | 0.3.4 to 0.4 |
| RO24 | Hot reloading; a REPL; the compiler running in a browser | None | Low. A model does not sit at a prompt | A backend | **Reject** | — |

### 4.4 Language design

| Id | What it is in Roc | Yo today | Fit for agent-written, verified code | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| RO25 | **Static dispatch in place of abilities.** A `where` clause names methods; any type with such a method fits; nothing declares that it implements an interface | Nominal traits. A generic body is checked against its `where` bounds (GCM-3) and proved against their contracted members (GCM-4). `duck(T)` is the structural opt-out (**measured**, `p5`) | Negative. A structural bound has nowhere to put a contract or a law. Roc's reference asks in prose that `to_hash` agree with `is_eq`; in Yo that is a trait's `ensures` | — | **Reject**; Yo has the unconstrained half as `duck` | — |
| RO26 | **Structural types get the derivable methods for free**: `==` on records and tuples, a tuple as a dictionary key. Nominal types opt in | Tuples have no `Eq`, `Ord`, `Hash` or `Debug` (the gap audit's G2). Two record values do not compare (**measured**, `p10`: E0610) | High; it is N5's reason | N5's | **Rider on N5**: the builtin covers unnamed structs as well as tuples | N5's (0.3.1) |
| RO27 | Open records `{ name : Str, .. }`, optional fields, `{ ..r, x }` | Closed (**measured**, `p6`); no spread | Low. A width-polymorphic parameter is a shape inferred per call | L | **Reject** | — |
| RO28 | **Opaque tag unions.** Other modules can neither build nor match the tags, so the tags can change | A struct or `newtype` with a `_` field is opaque (**measured**, `p3b`, `p3c`). A variant named `_Low` is public: built and matched from another directory (**measured**, `p3a`) | Medium. A model will read `_Low` as private, because `_field` is | S: one sentence in the pack and the manual (an opaque enum is a `newtype` over a private one), and a check on a `_`-prefixed variant | **Decided** (VERDICTS-121 Q2, `MEMBER_VISIBILITY.enum-has-no-private-part`): an error (E0409), payload labels included; no variant privacy | v0.2.92 |
| RO29 | **Type modules** (a file exposes one type) and a **package header that lists what the package exposes** | Every `export` of every module of a dependency is reachable (the gap audit's N2) | High; it is N2's reason | N2's | **Rider on N2**: Roc ships the public list as the first line of a package | N2's |
| RO30 | **Reference counting with in-place mutation when unique** | Unique owners; `Rc.make_mut` is the spelled form; `plans/archive/PERCEUS_REUSE.md` closed as no-go at a 1.8% ceiling | Negative. Roc's cost model is a run-time fact: "make sure nothing else is still holding onto the old version", or an update copies the list. The same mistake in Yo is E0901 or a written `.clone()` | — | **Reject**; deliberate | — |
| RO31 | Complete inference; annotations optional | Written signatures and specs | Negative. The signature is what `yo effects`, `yo diff` and a reviewing model read | — | **Reject** | — |
| RO32 | `var $x`: a sigil at every use of a reassigned local | `mut(x)` at the declaration; `&mut` at each lend | Low | A token at every use | **Reject** | — |

## 5. Notes on the candidates

### 5.1 RO1: a dependency is sealed by default

**What Roc has.** "These security guarantees can be relied on because
platforms have exclusive control over all I/O primitives, including how they
are implemented. There are no escape hatches that a malicious program could
use to get around them." A package that calls foreign
code does so "using primitives provided by the platform, which the platform
can disallow". The FAQ's summary: "Exclusivity is the point!"

**What Yo has.** A finer capability and four ways around it:

| Door | What a dependency can do through it | What is planned |
| --- | --- | --- |
| The ambient table | print, read and set the environment, read the clock, install a signal handler, exit the process | SG-1 reports the kinds per function; SG-2 lists them per package, "default: all" |
| `unsafe` and FFI | call any C function (`system`, `open`, `socket`) | UA-A and UA-B: a count of unsafe functions per module in the package's own ratchet file. Nothing lets a consumer refuse *(verify: whether `yo build` reads a dependency's file at all)* |
| A thread | `Thread(T).spawn`'s body is handed a fresh `Io` | a row of the ambient table; under GI, the root's `thread_io` (RO2) |
| `Io.native()` | the calling thread's native loop | needs `unsafe`, so it is counted with it |

A fifth is possible and not run to ground *(verify)*: whether a dependency's
own build description can add C flags or link inputs to its consumer's link.
Roc refuses that at the platform header (a path outside the platform's
directory is an "Invalid Target Path" error).

**The amendment.** SG-2's key covers all doors, and its default for a
dependency is deny (the names are not final):

```toml
[dependencies.parser-lib]
git = "https://example.com/parser-lib"
# no `allow`: parser-lib may allocate and panic. Everything else it does
# comes through the `Io`, allocator and handlers it is handed.

[dependencies.http-client]
git = "https://example.com/http-client"
allow = ["thread", "clock", "unsafe"]
```

- The root package keeps "all": it is the program.
- `yo build` fails when a dependency's computed set is larger than its list,
  naming the function and the kind.
- An install that widens what a package may do is one line in `yo.toml`, which
  `yo diff` (FL-3) shows as "ambient gained".
- std is not a dependency package, so nothing changes for it.

**Why the default matters.** With "default: all" the list documents what a
package does. With deny it is a gate: a reviewing model reads three words and
knows the rest of the dependency's behaviour is in its signatures, which is the
sentence `docs/en-US/CAPABILITIES.md` opens with and today cannot finish.

**First steps.** (a) SG-2's own census, widened: for `vendor/` and the
published packages (`markdown-yo`, `raylib-yo` and the rest), the ambient kinds
used and the unsafe counts. (b) One `issues/questions/` doc with the audit's
N2, since both are "what a package is to its consumer". `Touches:` the SG
ruling, `VERDICTS-112`, `BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.deps-in-manifest`.
(c) A line in `PACKAGE_MANAGER_DISTRIBUTION.md`: the registry does not open
before it lands.

### 5.2 RO2: the root is the platform

Roc's platform and Yo's root module answer the same questions:

| A Roc platform provides | A Yo root declares | State |
| --- | --- | --- |
| `malloc` and `free` | `global_allocator :: <GlobalAlloc value>` | landed (`src/main.yo`) |
| every I/O primitive, and how it is scheduled | `global_io :: <GlobalIo value>` | X7; GI, target v0.3.3 |
| the entry points the application must supply (`requires`) | `main`, in its two signatures | landed |
| what a crash does | Z16's handler | adopted, not built |
| which effects exist at all | RO1's list, for dependencies | proposed here |

**The join.** The gap audit's N7 says a restricted `Io` "is a real boundary
only if the thread door is closed with it". EX §16.5 says the closure of
`Thread(T).spawn` "receives `thread_io`'s answer on the new thread". So a
restricted `Io` declared as `global_io` is what every thread, pool task and
test body gets, and the thread door closes with no rule added:

```yo ignore
// The entry module of a tool that runs code it did not write.
{ Restricted, FsPolicy, NetPolicy } :: import("std/io/restricted");
global_io :: Restricted(fs : FsPolicy.ReadOnly("./workspace"), net : NetPolicy.Denied);

main :: (fn(io : Io) -> unit)({
  io.await(plugin.run(io)); // a refused operation answers IoError.PermissionDenied
});
export(main);
```

- Yo can do both sizes. Roc's restriction is the whole program's. Yo's is the
  whole program's (`global_io`) or one call's (`plugin.run(io.restrict(…))`,
  N7's form).
- **What it does not cover.** The twelve ambient rows and `unsafe`. A program
  is sandboxed when its root declares the restricted `Io` *and* its
  dependencies are sealed (RO1). Say so in the module's first paragraph.
- **Cost.** A decorator over `IoOps` (EX §15.4) and a `GlobalIo` impl whose
  `thread_io` wraps `Io.native()`. EX-3's acceptance already runs the async
  suites on a second `global_io`; this is a third.

### 5.3 RO13: `pure` as a verdict

**Roc's evidence.** Roc replaced `Task` with one bit and added no effect rows.
The bit pays for compile-time evaluation ("these functions are safe to evaluate
at compile time because the compiler knows they're pure") and for a boundary a
reader can see. Roc allows `dbg`, `expect`, `crash` and allocation in a pure
function.

**Yo's form.** The bit is computed and reported; no signature changes. A
function is `pure` when its body, and everything it calls:

- performs no ambient operation except allocation on the global allocator and
  `panic`;
- writes no module variable;
- contains no `unsafe(...)`;
- starts no operation on an `Io` and calls no handler (a trait value or a
  closure it was passed; a call through `Dyn` or a function value answers
  "unknown", which is not pure).

`yo effects --json` gains `"pure": true` or the first reach that broke it (the
callee and the kind). Its three consumers are planned items:

| Consumer | Today | With the verdict |
| --- | --- | --- |
| C4, promoting a plain function to compile time | A trial evaluation decides (`src/evaluator/ctfe/ctfe_analysis.yo`) | A pure function with comptime-shaped arguments is promotable by rule |
| K5, the discarded-call lint | Needs "pure" and has no definition of it | Uses this one |
| The verifier at an uncontracted callee | The caller falls out of the subset; the frame question is open (`issues/retired/modifies-clause-for-callee-side-effects.md`) | A pure callee writes nothing the caller can see: the frame is known without a `modifies` |

**Not a marker.** A `pure` keyword or a name suffix would be function
colouring (`MEMORY_SAFETY.no-unsafe-fn`) and would put a claim in a signature
that the SG ruling keeps in the report. If a claim is ever wanted, RO1's list
is the place: a package whose `allow` is empty is pure but for allocation.

### 5.4 RO14: literals checked at compile time

Roc's `from_quote` and its compile-time `Regex.compile` come from one rule: a
pure function whose arguments are constants runs under `roc check`. Yo's
hand-written form exists today and checks clean (**measured**, `p4`):

```yo
{ assert } :: import("std/assert");
Method :: enum(Get, Post);
method :: (fn(comptime(s) : comptime_str) -> comptime(Method))(
  cond(
    (s == "GET") => Method.Get,
    (s == "POST") => Method.Post,
    true => {
      comptime_assert(false, "expected GET or POST");
      Method.Get
    }
  )
);
main :: (fn() -> unit)({
  m := method("POST");
  assert(match(m, .Post => true, .Get => false), "checked at compile time");
});
export(main);
```

Two gaps:

1. **The diagnostic points at the checker, not at the literal.** With
   `method("PATCH")` the error is E0002 at the `comptime_assert` line, and its
   JSON has `"notes": []` (**measured**, `p4b`). A failed generic
   instantiation does carry "note: in `total` with T = C, instantiated here"
   (`p5b`). A failed comptime call should carry the same note with its
   arguments. This is S and is the adoptable part now.
2. **std's parsers cannot be the checker.** `Regex.new` is a plain function
   that allocates. Yo's CTFE runs functions with a comptime signature, and
   promotes a plain one only through `comptime_fn(f)` with a numeric or string
   result and no allocation (`COMPTIME_METAPROGRAMMING_AUDIT.md` §1.3, G4, C4).
   The form worth having validates at compile time and builds at run time:

```yo ignore
// std/regex, once a plain function that allocates can run at compile time:
lit : (fn(comptime(pattern) : comptime_str) -> Regex)({
  comptime_assert(Regex.new(pattern).is_ok(), "invalid pattern"); // today: E1101, `<unknown: bool>`
  …
})
```

   Candidates in std are every type parsed from text whose argument is usually
   a literal: `Regex`, `Url`, an IP address, a glob. `${x:>8}` is the
   precedent: its format spec is already checked at compile time (E0931).
   This waits for C4 and for allocation inside CTFE, so it is 0.4 at the
   earliest. RO13's verdict is what would make the promotion a rule instead of
   a trial.

### 5.5 RO16: a latency budget, starting at the floor

| Scenario | Roc 0.1.0 (**read**, release post) | Yo v0.2.89 |
| --- | --- | --- |
| The smallest program, cold | 7.6 ms (a 106-line platform template) | **4.1 s** user, 161 MB: `main :: (fn() -> unit)({});` (**measured**, `p0`) |
| A small program that imports the standard library | — | **13.0 to 13.7 s** user, 230 MB: 16 lines importing `std/assert` (**measured**, `p4`, three runs; 14.1 to 15.0 s with the tree binary) |
| A large project, cold | 874 ms (66,168 lines) | 261 to 284 s (`check ./src`, 340,150 lines; **cited**, `AGENT_ONLY_POSITION.md` §2, §3.5) |
| The same, warm | 20.8 ms | no cross-process reuse |
| The root module changed | 62.3 ms | 2.75 s for a leaf edit, in a resident `--watch` process only (**cited**) |
| A heavily imported module changed | 79.3 ms | not measured |

The Roc column is the first of the post's three charts, which its text orders
as `roc check`, `roc build --opt=dev`, `roc test`; the chart titles were lost
in extraction.

- **This is not like for like.** Yo's checker evaluates the 14,517-line prelude
  and the imported std closure from source in every process, type checking is
  compile-time evaluation, and from S6a a check also proves. Roc caches each
  checked module on disk *(the cache's format was not read)*.
- **The floor is the number that matters for a model.** The pack says "run
  after EVERY edit". At 13 s a ten-edit task spends two minutes inside `yo`
  before any of its own code is read.
- **What to adopt.** A harness with Roc's four scenarios plus the floor, over
  three fixed inputs (an empty `main`, `markdown-yo`, `src/`), counted in user
  CPU (the box is shared; wall time is not reliable). The numbers go in the
  release notes' performance section, and each has a ratchet. FL-1's "decided
  by" line gains the floor: a one-shot `yo check` of a small file answers in
  under a second from a resident process.
- **What it says about FL-1.** A resident process that still re-evaluates std
  per query does not remove the floor; the process has to hold the prelude and
  std evaluated. That is the state `--watch` already keeps
  (`INCREMENTAL_COMPILATION.md`, phase C).

`EVALUATOR_MEMORY_REDUCTION.md:47` records `yo check hello.yo` at 1.8 s for
v0.2.37. I did not establish that the machines are comparable (§9, F5).

### 5.6 RO23: a recording `Io`

Roc plans "tests generated from a recording of what actually happened during a
particular run of your program, which deterministically simulate all the I/O
that happened". In Yo every event-loop operation is an `IoVTable` entry, so a
recorder is a decorator: it forwards each operation to its inner `Io` and
appends the result to a log. A replaying `Io` is a complete executor that
serves the log back. Both are `IoOps` impls (EX §15), usable as `global_io` or
through `yo test --io replay:<file>`.

- **Its limit is the ambient table.** `Instant.now`, the thread's random
  generator and `env.var` do not pass through an `Io`. A replay is exact for a
  program that RO13's report shows free of those three kinds, and approximate
  otherwise. That is a cost of the SG ruling worth writing down; it is not a
  reason to reopen it.
- **Order of completion** is the schedule. `std/io/sim` already has to choose
  it from a seed; the recorder stores it.

## 6. "Always runs", evaluated

**What Roc says.** "If you like, you can run a program that has compile-time
errors like this. If the program reaches the error at runtime, it will crash.
This lets you try partially finished code or run tests for one part of your
code base while another part has checked errors. (Note that this feature is
only partially completed, and often errors out; it has a ways to go before it
works for all compile errors!)"

**Why it suits a person.** A person exploring a change wants to see something
run before fixing every caller. Deferring the errors saves attention.

**Why it is wrong for Yo.**

1. **A green result must say what it covered** (`AGENT_ONLY_POSITION.md` §1,
   RV-6). "A human learns to distrust a green light. A model reads green and
   moves on." A test run that passes while a module does not type-check is the
   hollow batch again, and the case of #2360, where `Type mismatch` was printed
   beside `evaluator OK` with exit code 0.
2. **The reason to defer is attention, and the position removed the person.**
   A model is not slowed by fixing the type error first. It is slowed by
   debugging a crash whose cause the compiler knew.
3. **It moves a compile-time fact onto a run-time path.** The error is found
   only if a test reaches it. Untested code with a type error ships as a crash.
4. **In Yo a type error is not local.** Types are values the evaluator
   computes; a failed `::` binding feeds specializations, `impl` registration
   and coherence, and the verifier proves a caller from its callees' contracts.
   "The rest of the program" is not well defined when one definition failed.
5. **Roc's own status line**: partially completed, often errors out.

**What the need is, and what Yo answers it with.**

| The need | Yo's answer |
| --- | --- |
| Run the tests of one part while another part is broken | Each test file is the root of its own binary and compiles only its import closure. A broken module that the file does not import does not block it |
| Try partially finished code | `todo()` (L4) and typed holes (N4): the author marks what is missing, it has a type, and a gate denies it. A hole the author wrote is not an error the compiler papered over |
| See every error, not only the first | RO19 |

## 7. Lessons that are not features

- **Exclusivity is the point.** A guarantee with an escape hatch is a
  convention. N7 said it about the thread door; Roc says it about the whole
  platform. It is the test to apply to RO1 and RO2.
- **One bit beat the effect system.** Roc dropped `Task` for a pure-or-effectful
  bit; Yo dropped the effect row for an `Io` value
  (`ERRORS_AS_VALUES.future-no-row`). Both ended at the smallest thing that
  marks the boundary.
- **Deleting before 1.0 works.** Roc removed abilities and `Task`, rewrote its
  compiler, and shipped 0.1.0 after eight years while telling users "not to
  expect stability". Yo's removals (macros, `ctl` and `unwind`, compile-time
  counting) follow the same rule (`AGENTS.no-compat-shims`).
- **Not self-hosting is a speed decision.** Roc's compiler is in Zig because
  "compiler performance is strongly influenced by how memory is used". Yo
  self-hosts, so `check ./src` is both the product and the loop. That is not a
  reason to change; it is why RO16 costs Yo more than it costs Roc.
- **Publish numbers from users' projects.** The release post measures named
  community projects, in four scenarios, in place of laboratory benchmarks.
- **A platform partitions the ecosystem.** A Roc package that does I/O runs
  only on platforms that expose that I/O, and an application has exactly one
  platform. Yo's one std over any `Io` avoids the partition. Keep it.
- **Automatic memory management can be fast.** `roc-deflate` runs within a
  median 2.6% (M1) and 8.9% (Ryzen 3900X) of C's libdeflate. That does not
  touch Yo's reason for unique ownership, which is that the cost is visible in
  the source (RO30).

## 8. Ranked top five, and the order

| # | Item | Size | Waits for | First step |
| --- | --- | --- | --- | --- |
| 1 | RO16, the latency budget | S | nothing | The harness and the floor's number on an idle box; a row in FL-1 |
| 2 | RO1, sealed dependencies | S to M | SG-1, UA-B | The census; one question doc with N2 |
| 3 | RO2, a restricted `Io` as `global_io` | S | EX-3, GI | A paragraph in EX §16.8: GI's acceptance gains the restricted root |
| 4 | RO13, the `pure` verdict | S | SG-1 | A definition in FX6 step 2's design; three probes per clause |
| 5 | RO23, record and replay | M | EX-3 | A paragraph in EX §3's decorator row |

Fillers, each one PR, in any quiet week: RO17 (E0601 names its roles), RO14's
call-site note, RO22 (`dbg`, after N5), RO28 (the sentence and the lint).

**What would change my mind.**

- RO1: the census showing that most packages need most kinds, so the list is
  noise. Then keep "default: all" and seal by opt-in.
- RO16: the floor measuring under a second on an idle box with the released
  binary. I do not expect it: user CPU, not wall time, is what was counted.
- RO19: TD-1's logs showing that consecutive failed checks are almost always
  the same definition. Then fail-fast stays as it is.

## 9. Found while probing

Not Roc ideas. This study was read-only, so none is filed; each needs an
`issues/` file or a ruling.

| | Finding | Probe | Kind |
| --- | --- | --- | --- |
| F1 | A failed `comptime_assert` inside a comptime function reports the assert's line with `"notes": []`; nothing names the call that passed the bad argument | `p4b` | bug, S3 (RO14) |
| F2 | `Expected compile-time value for "ok". Got runtime value.` carries no E-code | `p9` | bug, S3 |
| F3 | E0610 for `==` on two record values prints an internal type name, `<struct:struct_p10_main_r1c8_n0>` | `p10` | bug, S3; the missing `Eq` is N5 |
| F4 | An enum variant named `_Low` is public, while a field named `_x` is private | `p3a` | decided: an error (E0409), payload labels included (VERDICTS-121 Q2, RO28) |
| F5 | The one-shot floor: 4.1 s for an empty `main`, 13 s with `std/assert`, against 1.8 s recorded for `check hello.yo` at v0.2.37 (`EVALUATOR_MEMORY_REDUCTION.md:47`) | `p0`, `p4` | measure once on an idle box before believing either number |

## Sources

Read on 2026-12-16:

- <https://www.roc-lang.org/>, `/fast`, `/friendly`, `/functional`, `/tutorial/`, `/faq`
- The language reference under <https://www.roc-lang.org/docs/stable/langref/>: `platforms`, `modules`, `static-dispatch`, `tag-unions`, `errors`, `records`, `lists`, `boxes`, `types`, `compile-time`
- Richard Feldman, "Roc version 0.1.0, eight years in the making", 2026-11-30, <https://rtfeldman.com/roc-0.1.0>

Not read: the talks the pages link to, the Zulip archive, the compiler's source.

## Method

- Read `AGENTS.md`, `plans/ROADMAP.md`, `plans/DECISIONS.tsv` (187 rows), the
  Zig and Kotlin catalogues, `NO_LIBC_BY_DEFAULT.md`,
  `USER_DEFINED_IO_EXECUTORS.md` (§0, §2 to §4, §15, §16.5),
  `docs/en-US/CAPABILITIES.md`, `ERRORS_AS_VALUES.md`,
  `AGENT_ONLY_POSITION.md`, `plans/archive/ZEROLANG_AGENT_FIRST_LESSONS.md`,
  `ERROR_DIAGNOSTICS_OVERHAUL.md`, `plans/archive/PERCEUS_REUSE.md`,
  `pack/context.md` and today's gap audit.
- 21 `yo check` probes. Timings are user CPU from `/usr/bin/time`, three runs,
  on a 32-core box with a load average of 8.
- Not done: no build, no `yo verify`, no run of a compiled program, no Roc
  program compiled.

## Maintenance

Pull-only. When an item is adopted, it moves to the plan that owns it (SG-2
for RO1, EX-3 for RO2 and RO23, FX6 for RO13, FL-1 for RO16) and its row here
gains the link. A row whose premise changes is marked "premise stale,
re-decide" in place; rows are not rewritten.
