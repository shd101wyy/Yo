# VERDICTS-94 — keep, simplify or delete Yo's algebraic effects (Fable 5.2, 2026-11-27)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `origin/develop` `c1f2221be`; 16 probe files run with the installed v0.2.80 and its bundled std; a bracket-structure census (`v94-probes/census.py`, `census2.py`); two read-only inventories of `src/`. Nothing in the repo was edited or filed.

**Verdict: delete, in stages, and replace with what Yo is already building: errors are values (`Result` and L-1's `try(expr)`), capabilities are interface values (`Io`, `Allocator`, a closure or a record of functions). `ctl` and `unwind` leave the language in v0.2.86. Nothing starts before VBD closes except four bug reports.**

- What Yo has is not algebraic effects. It is capability parameters plus one checked non-local exit. No continuation is ever captured (§1).
- The resuming half has no user outside tests: 0 resuming handlers in `std/` and `src/`, and `ResumableException` has 0 uses (§2). A closure does the same job and can hold state, which a handler cannot (probe p04).
- The half that is used is an exception mechanism, and it is where the cost is. Four of the brief's five complexity hotspots belong to `unwind` and frame-bound handlers, not to resumption. Simplifying resumption (option b) removes about 13% of the effect-only code and none of those four (§3).
- The emitted C for a call that passes a handler is `call; if (__yo_effect_escaped) { drops; return dummy; }`. That is `try`, written by the compiler at every such call. Option (c) writes it in the source.
- Yo will have two error mechanisms the day L-1 lands. std's D1 rule already splits them ("effects on the `io` path, `Result` for pure transforms"), and the seam has cost three designs so far (§5).
- A `Result` contract proves today; the same function with `exn : Exception` is a subset error (p09).
- Probing for this verdict found four new defects in the mechanism's core path, one of them type confusion in safe code (§8). VERDICTS-89 found four more earlier today.

Confidence (*Judgment*): 90% that "keep as is" is wrong. 90% that resumption goes in every option. 70% that (c) is the right destination against (b2). 55% on the four-release schedule. The fallback, decided by a measured gate in v0.2.83, is (b2).

## 1. What Yo's effects are

Each line is a probe result or a source reading, not a judgment.

| Question | Answer | Evidence |
| --- | --- | --- |
| Is a resume immediate? | Yes. `return(v)` in a handler is a C `return v;` from an ordinary function. The call site continues with the value | p02; `generate_return` emits no effect code for it |
| Is a continuation captured? | No. No `setjmp`, no stack copy, no CPS of sync code. A handler cannot run code "after the rest of the computation", cannot resume later and cannot resume twice | grep of `src/codegen`; the only remnant is a dead `EffectCapturedVariable` design in `effect-analysis-types.yo` |
| Can a handler hold state? | No. A handler is capture-free by rule: "A regular function (using ->) cannot capture outer runtime variables" | p03 |
| What is `unwind(v)`? | A non-local exit to the function whose body holds the handler literal. It is a thread-local flag plus a value buffer; every call that may unwind is followed by a flag test that drops the frame's locals and returns | p01.c; `emit_effect_unwind_check` |
| Effect polymorphism? | A weak form: `generic(E : Type.Struct)` over a record of handlers, and `Future(T, E)` | p08b |
| Effect inference? | None. Everything comes from declared parameter types. `src/evaluator/effects/effect-analysis.yo` is dead code (never called outside `tests/internal`) | inventory |
| Multi-shot? | Not expressible: there is no continuation value | — |
| Is async built on effects? | No. `io.async` is a compiler-owned stackless transform. Effects only ride along as the bundle `E`. After IO-1b, `Io` is an interface value | IO plan §2.1 |

In Koka's vocabulary Yo implements the two cheap operation kinds, `fun` (tail-resumptive: the handler is a function call) and `final ctl` (never resumes: an exception), in Effekt's explicit capability-passing style. It does not implement the general kind, the one Koka calls `ctl`. So the brief's guess is right: **the real feature is capability passing plus an escape continuation.**

*Judgment.* "Algebraic effects" promises generators, user-defined async and backtracking. Yo has none of them and async is a separate mechanism. The name invites a comparison Yo does not win, for a feature whose distinctive half nobody uses.

## 2. Census by bracket structure

`census.py` lexes each file (comments and strings removed), builds the bracket tree and classifies. It has no types: a handler is recognised by the record or alias it is bound to, or by an `unwind(` in its body.

| | std | src | tests | tests/internal | cli-cases | docs/en-US |
| --- | --- | --- | --- | --- | --- | --- |
| `ctl(...) -> R` type expressions | 2 | 0 | 105 | 0 | 3 | 11 |
| named effect types (alias or record) | 2 | 0 | 50 | 0 | 2 | 5 |
| handler literals | 2 | 96 | 613 | 333 | 22 | 17 |
| … that unwind only | 1 | 95 | 515 | 236 | 19 | 13 |
| … that diverge (`panic`) | 0 | 1 | 9 | 5 | 0 | 0 |
| … that resume with a value (`return(v)`, a value tail, a unit fall-through at a fixed type, or mixed) | 0 | 0 | 85 | 0 | 3 | 4 |
| … generic-resume fall-through or value tail (VERDICTS-89 PR A/B's sweep) | 1 | 0 | 4 | 92 | 0 | 0 |
| `.throw(` sites | 113 | 1,753 | 46 | 1 | 10 | 3 |
| `unwind(` calls | 1 | 95 | 523 | 238 | 20 | 13 |
| `fn` signatures with an `Exception`/`IoExn` parameter | 45 of 4,281 | 853 of 7,266 | 47 | 20 | 10 | — |
| call sites passing an `exn`-named argument (lower bound) | 130 | 2,338 | 137 | 613 | 6 | — |
| `Future(T, IoExn)` / `Future(T, Io)` | 191 / 47 | 87 / 1 | 204 / 729 | — | 384 / 57 | — |

- The brief's grep counted 38 `ctl(` in `src/`. All 38 are diagnostic strings and comments. **`src/` declares no `ctl` type and `std/` declares two** (`Exception.throw`, `ResumableException(T).throw`).
- **The compiler uses effects purely as exceptions.** All 96 handlers are bound to `Exception`. 1,652 of the 1,753 throws are statements.
- **Catching usually discards the error.** 73 of 100 `throw :` lambdas in `src/` ignore their parameter (`_e -> unwind(ArrayList(DirEntry).new())`). The unwound values are `()` 31, `.None` 19, a `bool` 15, `Option(AnyError).Some(e)` 6. A capture-free handler can turn an error only into its installer's result, so a catch needs a wrapper function or `io.async` block whose result type is the caught shape (`src/build-runner.yo:1151`).
- **The largest Yo program outside the compiler uses none of it.** `markdown-yo` (56 `.yo` files; the local checkout, last built for v0.2.74): 0 `ctl`, 0 `unwind`, 0 `Exception`.
- **What async needs from effects:** a way to hand `io` and a handler to a future at `io.await`/`io.spawn`. The handler is the reason for the injection: a frame-bound value cannot be stored in a future that may outlive the frame. A spawned task is a boundary where the error value is lost (`JoinHandle.await` returns `.None`; `docs/en-US/ALGEBRAIC_EFFECTS.md`, "Semantics").

## 3. Where the complexity lives

Counted by function and line range, comments included, ±20%. `src/` is 328,401 lines.

| Bucket | Front half | Back half | Total | What it is |
| --- | --- | --- | --- | --- |
| **X** exception core | ~1,000 | ~1,620 | ~2,600 | `unwind` evaluation and typing; the flag protocol; install-site test; drops on unwind paths; the value buffer; unwind through state machines and the task-abort registry; `type_is_control_bound` and its 11 call sites |
| **R** generic resume | ~815 | ~110 | ~925 | specialising a handler body per throw-site resume type (`evaluate_ctl_function_body_inline` and the call path, ~460); `rv_generic`, `ctl_force`, `nrs_ret_bare` (~180); `all_paths_unwind` (85); `ctl_generic_ret`, the `void*` signature, ERM resume tails |
| **B** bundles and rows | ~945 | ~1,145 | ~2,100 | `Future(T, E)` parsing and compatibility; `io.async` binder pre-binding; bundle layout check; injection at await and spawn; effect setters in state machines |
| **A** analysis and tooling | ~1,340 | — | ~1,340 | `yo effects` (355); `effect-analysis.yo` and its types (944, dead) |
| unsure | ~90 | ~60 | ~150 | mostly dead |
| **Total** | | | **~7,100** | 2.2% of `src/` |

About 1,200 of these lines are dead today and can go in any option: `effect-analysis.yo` and `effect-analysis-types.yo` (944), `get_evidence_parameters` (always returns empty) and `EvidenceParameter` (~160), `_module_type_contains_ctl_field` (73, never called), three write-only context fields.

The brief's hotspots, mapped:

| Hotspot | Lines | Bucket | Removed by (b) | Removed by (c) |
| --- | --- | --- | --- | --- |
| Generic resume type | ~925 | R | yes | yes |
| Unwind through async state machines | ~400 | X | no | yes |
| Drops on unwind paths (unwind-only code; the shared drop elaboration is not counted) | ~480 | X | no | yes |
| Frame-bound escape checking | ~320 | X | no | yes |
| Install-site identification and the may-unwind decision | ~270 | X | no | yes |
| Effect bundles | ~2,100 | B | no | shrinks to `Io` injection; deletable once the row is fixed to `Io` (§7, E-6) |

- **A plain exception-capability design still needs X and B: about 4,700 lines.** Only R, about 13%, exists for the general mechanism, and most of R serves the generic-result encoding of "does not return", not resumption with a value. Resumption at a fixed type is free in the compiler: it is a function call.
- The cost outside the line count is the defect rate. About 60 files in `issues/fixed/` name the mechanism in their title and about 100 mention `unwind(` or the flag in their text; 9 are open, with 6 open questions. Most are drops, temporaries and flags on unwind paths.
- Programs that never use a handler pay too. A hello-world emits 26 `if (__yo_effect_escaped)` tests (p00), because a call through any function-typed value may unwind.
- On a micro-benchmark of the no-error path (200M iterations, three calls each, `--optimize 2`), the `exn` version takes 2.6–3.0 s and the `Result` version 1.8–2.0 s (p06). One data point on small values, not a claim about the compiler.

## 4. The options

### (a) Keep as is

Semantics unchanged. Nothing is lost and nothing migrates. What stays open: R's encoding (VERDICTS-89 PR A/B make it sound, not simple), F1–F4 below, 9 open issues, the verifier's lever L2, AFA-3 carrying unwind into the embedded-frame protocol, and two error mechanisms after L-1.

### (b1) Two `ctl` shapes: a fixed-type resuming operation and `-> never`

VERDICTS-89 §6's direction. Deletes R (~925 lines) and the E0627 rules. Keeps a type, `ctl(ps) -> T`, whose only difference from `fn(ps) -> T` is that its handler may also unwind, used by 5 handlers in the tree, all in tests. Size: 4 PRs over two releases, one seed flip for `Exception.throw`.

### (b2) Exceptions plus capability records

- `ctl(ps) -> never` is the only `ctl` type, and `unwind(v)` the only thing special about its handler. A handler ends in `unwind(v)` or diverges, which the ordinary rules check (E0604/E0605, VERDICTS-89 p18–p20).
- An operation that returns is a `fn` field, a `&mut Impl(FnMut(...))` or a `&Dyn(Fn(...))` parameter. It may capture state (p04: a counting closure through both static and dynamic dispatch, v0.2.80).
- A callback that may fail takes the capability as an argument: `ask : (fn(q : &String, exn : Exception) -> i32)`.
- Lost: a handler that chooses at run time between resuming and unwinding (5 in tests); `ResumableException` (0 users).
- Migration: 85 resuming handlers in tests become functions or closures; `Exception.throw` flips to `-> never` one seed after VERDICTS-89's findings 2 and 3 are fixed. Same size as (b1) plus the test rewrite.
- It is the exact form of "exceptions as a capability", and it leaves X, B, the frame-bound rules and the two-mechanism seam where they are.

*Judgment.* Followed to its end, (b2) is (c). A handler that only unwinds is a catch block that cannot see its own frame's locals. Its exact form runs after the unwind, in the installer, with the locals in scope, and yields a value at the guarded expression. That is `match(guarded, .Ok(v) => v, .Err(e) => recovery)`.

### (c) Delete; errors are values

- **Failure:** `Result(T, E)` with a real error enum, `AnyError` as the open form, `try(expr)` to propagate (L-1, adopted).
- **Capabilities:** `io : Io` (`{ctx, vtable}`, IO-1b), allocators by argument, user capabilities as closures or records of functions. No `ctl`, no `unwind`, no control-bound types.
- **Async:** `Impl(Future(Result(T, E), Io))` and `try(io.await(f, io))`. An error survives a `spawn`: the `JoinHandle` yields the `Result`.
- **Divergence:** `panic` and `never`, unchanged.

A catch site, from `src/build-runner.yo:1151`:

```yo ignore
// today: the handler sits in a wrapper block so that its unwind has a frame to end
swallow := Exception(throw : (_e -> unwind(ArrayList(DirEntry).new())));
e.io.await(read_dir(Path.new(owned_dir.clone()), e.io), IoExn(io : e.io, exn : swallow))

// (c): the recovery is at the call, and sees the locals
match(io.await(read_dir(Path.new(owned_dir.clone()), io), io), .Ok(entries) => entries, .Err(_) => ArrayList(DirEntry).new())
```

**What is lost.**
- The badge.
- Propagation without touching the result type, and several independent error channels as separate parameters without composing error enums. Replaced by `From` (S-1) and `AnyError`.
- The installer choosing "panic at the throw site". Replaced by `expect` in tests.

**Migration** (sizes in §2): 853 signatures, 1,753 throws, at least 2,338 propagating calls and 96 catch sites in `src/`; 45, 113, 130 and 2 in `std/`; about 970 handler literals in tests (808 bound to `Exception`), with `tests/algebraic-effects.test.yo` (2,696 lines) deleted.

- **It is mechanical.** The rewrite is type-directed and the compiler already computes its condition (`_call_may_unwind`): drop the `exn` parameter; `T` becomes `Result(T, AnyError)`; a tail `e` becomes `.Ok(e)`; `exn.throw(x)` becomes `return(.Err(x))`; `f(a, exn)` becomes `try(f(a))`. A catch site is mechanical too, because a handler is capture-free: `h := Exception(throw : (e -> unwind(V))); r := f(a, h)` is `r := match(f(a), .Ok(v) => v, .Err(e) => return(V))`. A `yo fix --errors-as-values` migration does it and is retired afterwards.
- **There is no flag day.** The two styles interoperate today (p07, v0.2.80, ASan-clean). Top-down, a converted function keeps its body and adds one line, `exn := Exception(throw : (e -> unwind(.Err(e))));`. Bottom-up, an unconverted caller writes `match(new_f(a), .Ok(v) => v, .Err(e) => exn.throw(e))`. Each directory converts alone and the fixpoint gates each step.
- **Seed gating:** `try` in the compiler one release before `std/` and `src/` use it (L-1's split, unchanged). The final deletion needs no seed: the tree no longer names what is deleted.

**Risks.**
- Compiler time, RSS and `-O0` stack frames with `Result(T, AnyError)` returned by value from 853 functions. Unmeasured; the v0.2.83 pilot is the gate.
- Merge load: 154 of 273 `src/` files change. Run directory sweeps in announced windows, as the kebab and flatten sweeps did.
- Error-type design in std (`IoError` and friends). Start at `AnyError`, type them per D1 afterwards.

### Ranked

| Rank | Option | Hotspots closed (of 5) | Effect-only lines left | Error mechanisms after L-1 | Verifier | Size | Confidence it is right (*Judgment*) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | **(c) delete; `Result` + `try`, interface values** | 4, and the 5th shrinks | ~2,100 (B), deletable later | 1 | in the subset today (p09) | ~8 PRs, v0.2.83–86, one seed split (L-1's) | 70% |
| 2 | (b2) `ctl -> never` + `unwind`; resumption is a function | 1 | ~4,700 | 2 | needs lever L2; handlers stay outside | ~5 PRs, two releases, one seed flip | 20% |
| 3 | (b1) fixed-type resume and `-> never` | 1 | ~4,700 | 2 | as (b2), plus resuming handlers | ~4 PRs | 7% |
| 4 | (a) keep | 0 | ~7,100 | 2 | as (b1) | 0 | 3% |

## 5. LLM authorship and "explicit over implicit"

*Judgment throughout; the tree has no A/B measurement of models writing either style. E-2 below takes one.*

- **Prior.** Models write `Result` and `?` constantly and Zig's `try expr` often. The pack has to teach the opposite mapping in its Rust table: `io::Result<T>` is "`exn : Exception` and `io : Io`, `-> Impl(Future(T, IoExn))`". STD_RUST_ALIGNMENT lists the same row as a deliberate difference. Under (c) it becomes an alignment.
- **Threading a parameter is easy; installing a handler is not.** `f(x, exn)` is the pattern models handle well (allocators, contexts). The hard part is the catch: a lambda in a record, capture-free, whose `unwind` ends the whole enclosing function and must have that function's result type. The docs spend a section on the trap ("An unwind skips the code after the call") and its helper-function idiom. A model's instinct is a `try`/`catch` that sees locals; the 73% of `src/` handlers that discard the error show what the construct does to that instinct.
- **One way.** After L-1 a model must choose between two propagation mechanisms by a policy rule (D1). The seam has already cost designs: `ASYNC_LINES_NEEDS_A_NONTHROWING_READ` ("not a stream problem but an error-style one"), the `Result`-returning core under the HTTP server (`issues/fixed/unwind-from-a-handler-installed-inside-io-async-exits-main-with-rc-0.md`), and `try_*` twins in std.
- **Reviewer.** `try(f(x))` says: this call may end this function, with its error. `f(x, exn)` says: this call may end some function above, the one that built `exn`; find it by tracing the parameter. Both are marked. Only the first is local.
- **Explicit over implicit.** The trajectory is already one-way. `using`/`given` went so that effects became parameters (`plans/archive/EXPLICIT_EFFECTS.md`, for LLM locality). `Io` became an interface value. VBD is deleting implicit copies. What remains implicit here is the branch after every call that carries a handler, the drops on it and the choice of the frame it ends. `try` and `match` spell all three.
- **Macros were deleted for non-locality.** `unwind` is the one remaining construct that transfers control across frames. It is lexically traceable, which macros were not, so this is a weaker case than the macro one, and it is not the main argument. The main argument is duplication with `Result` and the cost in §3.

## 6. Interaction with in-flight work

| Work | Under (c) |
| --- | --- |
| **VERDICTS-89 PR A/B** | Proceed unchanged in v0.2.81. They close an S1 and an S2 in shipped compilers and (c) takes four releases. They become moot at E-5, which deletes the checks with `ctl`. The parked `-> never` question (`issues/retired/2026-11-27-a-non-resuming-operation-is-ctl-returning-never.md`) is answered "not adopted; the operation is deleted" if (c) passes its gate, and adopted as written if the fallback is taken. Its blocker "a call through a function value typed `-> never` does not coerce" is a general bug and is fixed either way |
| **VBD rows 10–14** | Independent. Unwind-path drops keep working through `drop_in_place` until E-5, which deletes the unwind-only drop code (~480 lines) and leaves the paths shared with `return`/`break` |
| **STD_RUST_ALIGNMENT L-1** | Becomes the keystone and keeps its slot (first post-VBD language item). Add to its scope: `try` inside a closure or an `io.async` body returns from that body; `try` on `Option`; the error conversion through `From` by value |
| **IO_INTERFACE_AND_STD_RUNTIME** | IO-1b and IO-1c unchanged. "The effect row `E : Type.Struct` is unchanged" still holds; after E-3 every std row is `Io` and `IoExn` is deleted. `ASYNC_LINES_NEEDS_A_NONTHROWING_READ` dissolves: `read_line` returns a `Result` |
| **ALLOCATION_FREE_ASYNC** | AFA-3 (v0.2.83–84) must carry today's unwind catch and abort registry into the embedded-frame protocol, because exceptions still unwind through tasks then. Port it minimally and do not extend it (no unwind value through `io.spawn_scoped`). E-5 deletes the unwind half of abort; `JoinHandle.abort()` and the abort walk stay. If lanes allow, run E-3 before AFA-5/AFA-6 so std's async code is rewritten once |
| **DEFAULT_ON_VERIFICATION S5 / SELF_VERIFICATION L2** | Do not build L2 ("exceptions as exit paths", 13.7% of `src/` signatures). `Result` is ordinary data: p09 proves `ensures(match(result, .Ok(q) => …, .Err(_) => (y == i32(0))))` and refutes its negation, while the `exn` twin is "parameter outside the integer/bool/array subset" |
| **`yo effects`** | Kept. It reports `io`, the allocator and `fallible` (a `Result` result) from signatures |

## 7. The staged plan

| PR | Release | Seed | Content | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- |
| **E-0a** | v0.2.81 (docs only) | no | File F1–F4 with their reproducers. One line in `yo-design.instructions.md`: no new `ctl` type in `std/` or `src/`; a new fallible std API returns `Result` | refs check |
| **E-0b** | v0.2.82 | no | Fix F1 and F4 with one change: a synchronous frame catches an unwind only when `__yo_unwind_target` is one of its own handler literals (`context.unwind_catches` is already computed for every function; `await.yo:532` is the model). The static `_call_is_handler_installation` goes. Fix F3 (a `ctl` value is not an `fn`) and F2 (a closure at a `ctl` slot is an error) | p01, p01b, p05, p08, p03b as tests; emit-diff explained; fixpoint |
| **E-0c** | v0.2.82 or v0.2.83 | no | Delete the dead effect code (~1,200 lines) | emit-diff identity |
| **E-1** | v0.2.83 | A | L-1 as planned: the `try(expr)` builtin | L-1's |
| **E-2** | v0.2.83, on a dev-built compiler | — | `plans/ERRORS_AS_VALUES.md`. The `yo fix --errors-as-values` migration. Pilot: `std/fs`, `src/build-runner.yo`, `src/lsp/` (about 40% of the handler installs, with async). An evals run: the same tasks written in both styles | **The gate.** Stage-2 `check ./src` wall and RSS, `yo.c` size, and `-O0` `check ./src` on the default stack, each within +3% of the base. Pass: continue. Fail: stop and take (b2) |
| **E-3** | v0.2.84 | B | std flips: no `exn` parameter, `IoExn` deleted, `Future(Result(T, E), Io)`. `Exception` stays exported while `src/` uses it. Tests, cli-cases, docs and pack in the same series; `src/`'s std call sites adapted by the tool | develop's battery; cli-diff; `markdown-yo` rebuilt |
| **E-4a–d** | v0.2.84–85 | B | `src/` by directory: lsp, doc, formatter; build, manifest, resolver; codegen; evaluator. Top-down adapter first, then the tool removes `exn` beneath it | fixpoint and a time/RSS row per PR |
| **E-5** | v0.2.86 | no | Delete `ctl`, `unwind`, `Exception`, `ResumableException`, the control-bound rules, the flag protocol, the value buffer, the unwind catch in state machines and the registry's unwind half; `tests/algebraic-effects.test.yo`. `ctl` and `unwind` become unbound names whose E0401 help names `Result` and `try`. Docs and positioning (§9) | fixpoint; C size and stage-2 time table |
| **E-6** | a question, filed with E-3 | — | When every row is `Io`, should `Future(T, E)` keep a row? Decided with ALLOCATION_FREE_ASYNC; it is what deletes bucket B | — |

- v0.2.81 is untouched: E-0a is four issue files and one sentence.
- *Judgment.* Five to six lane-weeks for E-2 to E-5, most of it gate time.
- **The fallback, if E-2 fails its gate:** (b2) in two releases. Fix VERDICTS-89's findings 2 and 3; a `yo fix` repair `ctl(generic(R : Type), ps) -> R` to `ctl(ps) -> never`; `generic` on a `ctl` and a `ctl` with a non-`never` result become errors; `ResumableException` is deleted; R is deleted; std's `Exception.throw` flips one seed later. E-0a–c are the same in both paths.

## 8. Findings to file (seen in passing; I filed nothing)

1. **F1 (S1): a synchronous frame that installs a handler catches an outer frame's unwind.** `inner` installs `b`, receives `a` and calls `leaf(which, a, b)`. When `a` unwinds, `inner` returns the value as its own result and `outer`, the installer, keeps running (p01: prints 1100, expected 100). With different result types it is type confusion: `inner` reads `outer`'s `i32(100)` as a `String` (p01b: ASan SEGV at `0x747900000064`). Root: the install branch of `emit_effect_unwind_check` (`src/codegen/exprs/return.yo:1599`) tests only the flag. The handler stores `__yo_unwind_target`, but only the async paths read it (fixed there 2026-09-29).
2. **F4 (S2): a handler record built inline in the call is not an installation.** `might_fail(Eff(raise : raise, log : log))` in the frame that binds `raise`: the unwind passes the installer and the process aborts with "unhandled effect unwind escaped to top level" (p08, p08c). Binding the record first works (p08b). Root: `_call_is_handler_installation` (`src/codegen/exprs/other-fn-call.yo:1866`) tests only arguments that are atoms. Same root as F1: the install site is guessed from syntax.
3. **F3 (S2, S1 with F1): a `ctl` value is accepted at an `fn` slot, so a handler leaves its install frame.** `make :: (fn() -> Plain)` returns its local handler; a later call unwinds with no installer and `main` ends silently with rc 0 (p05). The docs' rule 5 says the direction is rejected. Root: the `Func` branch of `src/types/compatibility.yo` never compares `is_control`.
4. **F2 (S2): a capturing closure bound to a `ctl` slot passes `yo check` and emits invalid C** (p03b: "initializing 'void *' with an expression of incompatible type").

## 9. Docs and positioning

**The README and docs should not say "algebraic effects", in any option.**

- Two sentences are false today and one becomes false in v0.2.81. `docs/en-US/ALGEBRAIC_EFFECTS.md:5` says "one-shot delimited continuations"; nothing is captured. `README.md:31` says "async is the builtin `Io` effect"; after IO-1b `Io` is an interface value. `ASYNC_AWAIT.md:5` says async works "via algebraic effects"; it is a compiler transform. Correct these three with IO-1b's docs PR; do not rename the page for four releases.
- **After E-5:**
  - README: "Explicit capabilities: I/O, allocation and failure are in every signature (`io : Io`, an allocator argument, a `Result`), and `yo effects` reports them."
  - ROADMAP positioning: "…and adds explicit capabilities, comptime and a built-in verifier."
  - `ALGEBRAIC_EFFECTS.md` is deleted in both languages, with no history section. `ERROR_HANDLING.md` describes `Result`, `try`, the `Error` trait and `AnyError`. A short `CAPABILITIES.md` holds what is still true and still distinctive: a signature is its capability list, a callee cannot use what it was not handed, and `yo effects` reads it without bodies.
- *Judgment.* The claim that survives is the one that was unique in practice. "Every function's signature lists what it can do, checked, with no ambient authority" holds for `io`, allocators and failure, and it is what the sandbox and agent story uses. A resumable effect that no program used is not what makes Yo distinct.

## 10. Maintainer summary

Yo's "algebraic effects" are capability parameters plus one checked non-local exit; no continuation is ever captured, a handler cannot even hold state, and the resuming half has no user outside tests. What the compiler and std use, 1,866 throw sites, is an exception mechanism, and that half carries the cost: about 2,600 lines for `unwind`, drops on unwind paths, frame-bound checks and unwind through async, about 60 fixed and 9 open issues, four new defects found while probing for this verdict (one is type confusion in safe code), and functions the verifier cannot enter. Simplifying resumption removes 13% of the code and none of that. Yo is already building the replacement: `Io` is becoming an interface value, `try(expr)` is the first post-VBD language item, and `Result` contracts prove today. I recommend deleting `ctl` and `unwind` in stages after VBD: land `try` in v0.2.83 and measure a pilot there; move std in v0.2.84 and the compiler in v0.2.84–85 with a `yo fix` migration (the two styles interoperate, so there is no flag day); delete the mechanism in v0.2.86. If the pilot costs more than 3% in compiler time or memory, fall back to exceptions only (`ctl(...) -> never` plus `unwind`, with resumption as a plain function). VERDICTS-89 PR A/B go ahead unchanged, v0.2.81 is untouched, and the docs should stop saying "algebraic effects" either way.

## Probes

`~/Workspace/Yo-wt/v0273/fable/v94-probes/p/`, v0.2.80 and its bundled std. Binaries, emitted C and the exported tree were deleted after the runs; `git -C ~/Workspace/Yo archive origin/develop src std tests docs plans pack README.md issues .github/instructions | tar -x -C v94-probes/tree` restores the tree the census scripts read. Their output is in `census-output.txt` and `census2-output.txt`.

| Probe | Shape | Result |
| --- | --- | --- |
| p00 | hello world, no handler | 26 `if (__yo_effect_escaped)` tests in the C |
| p01 | `inner` installs `b`, forwards `a`; `leaf` calls `a` | prints `which=0 -> 1100`; expected 100 (F1) |
| p01b | the same with `outer : i32`, `inner : String` | check OK; ASan SEGV (F1) |
| p02 | a resuming handler; a named `fn` at a `ctl` slot | 42 and 10; resume is a plain call |
| p03 | a `->` handler reading a local | rejected: handlers are capture-free |
| p03b | a `=>` closure at a `ctl` slot | check OK; invalid C (F2) |
| p04 | a counting closure as `&mut Impl(FnMut)` and as `&mut Dyn(FnMut)` | 42, 42, `calls=4` |
| p05 | a handler returned as a plain `fn`, called later | check OK; silent exit, rc 0 (F3) |
| p06 | 200M iterations: `exn` threading against `Result` + `match` | 2.6–3.0 s against 1.8–2.0 s |
| p07 | new-over-old with a one-line adapter; old-over-new with a `match` | all four paths correct, ASan-clean |
| p08, p08c | a handler record built inline in the call | "unhandled effect unwind escaped to top level", rc 134 (F4) |
| p08b | the same record bound first, through `generic(E : Type.Struct)` | `go=-1` |
| p09 | `yo verify`: a `Result` function with an `ensures` over `.Ok`/`.Err`; its `exn` twin | ok, 2 obligations proved; subset error |
| p09b | p09 with the `.Err` clause negated | refuted |
