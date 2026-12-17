# VERDICTS-96 — the final decision on `ctl` and `unwind` (Fable 5.2, 2026-11-28)

Status: the verdict as delivered. Adoption is the coordinator's and the maintainer's.
Fact base: `origin/develop` `06c6306f3`; VERDICTS-89, -94 and -95 with their probes; the adopted `plans/backlog/CAPABILITIES_AND_HANDLERS.md` (#2118), ALLOCATION_FREE_ASYNC, STD_RUST_ALIGNMENT, DEFAULT_ON_VERIFICATION, SPEC_AND_PROOF, SELF_VERIFICATION and the roadmap; 21 new probe files run with the installed v0.2.80, its bundled std and Z3 5.1.0; four census scripts over an export of the tree (`v96-probes/`). Nothing in the repository was edited or filed, and no web request was made.

What changed since VERDICTS-95 is the weighing. The maintainer (2026-11-28): the mechanism "introduces too much complexity, might be hard for verification, and having two ways of handling error/exception make our std inconsistent". Three facts are also new, all from this verdict's probes (§2.2, §2.3, §5).

**Verdict: delete `ctl` and `unwind`. Errors are values. This is option (c), VERDICTS-94's plan, with the five amendments of §6. It is not a close call any more.**

- VERDICTS-95 kept the mechanism for one reason and said so: differentiation. Its own expected path (65%) already moved the errors of `std/` and `src/` to `Result`. On that path the mechanism has no user in `std/`, in `src/` or in the largest outside program, and it still costs about 5,000 lines, eight to thirteen PRs to make sound, and a research project (H-0 to H-4, 50% to land by v0.2.90) to make it worth having (§1).
- Each of the three concerns has a measurement behind it (§2).
  - **Complexity.** The cost is the exception half, which every "keep" option keeps. Deletion removes seven defect classes and adds none that does not ship today.
  - **Verification.** A contract speaks about the value a caller receives. `unwind` hands a value to a different function than the one that was called. In probes v02 and v03 a verified caller proves an index and a divisor from the contract of a function whose handler unwinds a value that breaks it; the proved check then fails at run time. The `Result` twin is refuted with a counter-example (v04).
  - **std.** 236 std signatures fail through a handler and about 195 through a `Result`. 14 functions are exported twice to bridge the two.
- `Result` is not free for the verifier either. An early `return`, which is what `try` produces, skips today's run-time contract check too (v11, v12) and is outside the verifier's subset (v06). The repair is one to two lane-weeks of general contract and verifier work that 5,255 `return(` sites in `src/` need anyway (§2.2).
- The part of real handlers that VERDICTS-95's audit found clearly valuable is generators. They need frames, not `ctl` or `unwind`, and become a question of their own after AFA-7 (§3).
- The compiler's own tree cannot reach F1, F4 or F5: a census finds no such statement in `src/` or `std/`. None of F1–F7 is fixed (§5).

Confidence (*Judgment*):

- 75% that deletion is the right path. VERDICTS-95 gave it 30% with differentiation as the tiebreaker.
- 90% that the errors of `std/` and `src/` should be values whatever happens to the mechanism. This part is no longer gated on a pilot.
- 85% that, once errors are values, a mechanism with no user should not be kept as the seed of handlers.
- 13% that VERDICTS-95's path is the better one; 8% for (b2).
- 60% on the release placement of §6.

What would change my mind:

1. **The pilot.** After one repair round, stage-2 `check ./src` is still more than 10% slower or larger, or `-O0 check ./src` no longer fits the default stack. Then the decision reopens with (b2) as the candidate.
2. **A program.** Something the maintainer wants to exist within ten releases that needs a handler which keeps its continuation, and that a generator or a closure cannot express. Neither audit found one in the tree.
3. **The goal.** Handlers put back as the product's first differentiator, above the verifier. Then VERDICTS-95's path is right, at the price in §1.
4. **`try` itself.** L-1 showing that an early exit with live temporaries is as defect-prone as the unwind path was. `return` inside a `match` arm ships today (VERDICTS-94 p07, v06), so I expect not.

## 1. The reweighing

VERDICTS-95 ranked "(d) core now, (e) after AFA, error style by the pilot" first at 40%, deletion second at 30%, and wrote: "without the differentiation goal I would still say delete". Its own tables, read under the maintainer's three weights:

| Question | VERDICTS-95's answer |
| --- | --- |
| What does today's mechanism do beyond `Result` plus a closure? | "Small": one handler choosing at run time between answering and aborting. Five handlers do it, all in tests (§4 there) |
| Which error style will `std/` and `src/` end on? | `Result`, at 65% (§5 there) |
| What does (e) reuse of today's mechanism? | "None of the flag protocol, none of the generic resume and none of the bundles": the `ctl` type former and the handler-literal checks, about 1,000 of 7,100 lines (§4 there) |
| Can (e) be verified? | A `handle` expression, a clause with `k` and a generator are outside the subset (§2.6 there) |
| Will (e) land? | 75% that H-1 to H-3 can be made sound; 50% by v0.2.90; H-6 is an open XL |

So the decision has two parts.

- **Part 1: the errors of `std/` and `src/` become values.** VERDICTS-95 expected it and left it to a pilot. All three of the maintainer's concerns are about this part, and none of them is something a ±3% performance number measures. Decide it now.
- **Part 2: with part 1 done, is a mechanism without users kept as the base of (e)?** It would be kept for 1,000 reusable lines and for a surface that 5 test handlers use, at the price of the K-items.

Lane-weeks to the end of each path (*Judgment*; sizes are VERDICTS-94 §7 and VERDICTS-95 §2.8, §3.1; L-1 is in every row and not counted):

| Path | Before any new capability exists | The new capability | Total |
| --- | --- | --- | --- |
| **(c) delete** | E-0b, E-0c, E-1v: about 2. E-2 to E-5: 5–6 | Generators later, behind their own gate | 7–8 |
| (d)+(e), errors move to `Result` (VERDICTS-95's 65% branch) | K-core 3–4; K-7 1–2; K-9 about 2; E-2 to E-4 about 5 | H-0 to H-4: 10–12 | 21–25 |
| (d)+(e), errors stay on `exn` | K-core 3–4; K-7 1–2; K-9 about 2; K-11 1–2; K-12 1–2 | H-0 to H-4: 10–12 | 18–24, and two mechanisms for good |

## 2. The three concerns

### 2.1 Complexity

Lines are VERDICTS-94 §3's count (±20%; not recounted here).

| Bucket | Today | (c) at E-5 | (d) core and K-7 | (d)+(e) at H-3 |
| --- | --- | --- | --- | --- |
| X: `unwind`, the flag protocol, drops on unwind paths, frame-bound checks, unwind through tasks | ~2,600 | 0 | ~2,600, plus K-2 | the front half stays; the back half (~1,600) is replaced by a status protocol |
| R: generic resume | ~925 | 0 | 0 after K-5 | 0 |
| B: bundles and rows | ~2,100 | ~2,100 until the row question (E-6), then 0 | ~2,100 until K-7 and the same question | the same |
| A: analysis and tooling | ~1,340 (944 dead) | `yo effects`, 355 | 355 | 355, plus `suspends` |
| New code | — | `try` (in every path) | a handler's origin (K-7); about 1,000 verifier lines if `exn` stays (K-12) | `handle`, `k`, the T1–T9 checks, sync functions lowered as frames, `gen`: three PRs of size L to XL, not sized in lines |
| **Effect-only total** | **~7,100** | **~2,450, then ~355** | **~5,000** | not known. *Judgment:* not below today's |

Defect classes kept under each path:

| Class | Evidence | (c) | (d) core | (d)+(e) |
| --- | --- | --- | --- | --- |
| Which frame catches an unwind | F1 (S1), F4 | gone | closed by K-1 | gone at H-3 |
| One value buffer per thread | F5 (S1) | gone | closed by K-2 | gone at H-3 |
| A frame-bound value that escapes | F2, F3, F6, five fixed issues | gone: no value is frame-bound | K-3 as a stopgap, then K-7 | by origins (T5) |
| Drops, temporaries and flags on the unwind path | the largest historical class (about 60 fixed issues name the mechanism); 2 open | gone: `try`'s exit is `return`'s | open until K-11, which is built only if `exn` stays | replaced by the abort walk |
| Unwind through tasks | 2 open (S2) | gone | K-8, inside AFA-3 | — |
| "Does not return" as a polymorphic result | VERDICTS-89's four findings | gone | K-4, K-5 | — |
| Bundles | 2 open; three designs lost to the seam (VERDICTS-94 §5) | gone with E-6 | until K-7 | — |
| A contract skipped by the exit | F8 (§2.2) | the `return` half is a rewrite inside the function | the catch site must run the asserts | — |
| New classes | — | an early exit with live temporaries, which is `return` in a `match` arm and ships today | none | continuation affinity; borrows across a perform (T6); boxed recursion; suspendable closures through generic higher-order functions (H-6, "where Rust's effect generics and Zig's colourless async stalled") |

What an author has to hold in mind:

- **Today.** `docs/en-US/ALGEBRAIC_EFFECTS.md` is 570 lines against 157 for `ERROR_HANDLING.md`. Its rules: a handler captures nothing; `unwind` ends the function that built the handler, not the one that called it; an unwind skips the code after the call; a handler cannot be returned, stored or captured; a future needs the `IoExn` bundle and `e.io.await(f, e)`; an error is lost at a `spawn`.
- **Under (c).** `Result`, `try`, `match`, `From`.

*Judgment.* The complexity the maintainer feels is not resumption. It is the exception half, and (a), (b) and (d) all keep it. Only (c) and a finished (e) remove it, and (e) replaces it with a larger mechanism.

### 2.2 Verification

**What the two plans need from errors.**

- DEFAULT_ON_VERIFICATION D10: a dependency's contract is its consumer's assumption, std included. So a contract has to hold on every exit that hands the caller a value.
- D2 and D7: the default mode is `verify+`. Its promise for a contract it cannot prove is "the runtime assert stays".
- S5 and G4: the subset has to cover real code. 13.7% of `src/` signatures take `Exception` (SELF_VERIFICATION, lever L2), and "parameter outside the integer/bool/array subset" is the most frequent reason a function is outside (DEFAULT_ON_VERIFICATION §2.2).
- SPEC_AND_PROOF §4.2: a specification may call a `logic` function or a spec-transparent one (no contract, a functional body). A pure `Result` function qualifies. A function that takes a handler never can: what it means depends on a value its caller built.
- SPEC_AND_PROOF §2.1: seven false proofs came from one rule, "a path that panics owes nothing", applied where nothing stops the program. `unwind` is the second such path in the language, and the only one the program survives.

**Probes** (v0.2.80; the table at the end has the files):

| Probe | Shape | Result |
| --- | --- | --- |
| v01 | `clamp` has `ensures(r <= i32(10))` and installs a handler that does `unwind(i32(99))` | `yo verify`: a subset error at the handler literal ("call to an uncontracted, untyped callee"). Runtime mode: prints 99; the `ensures` assert does not run |
| v01c | the same under `Pragma.VerifyOrAssert`, the planned default | the report says "verify+ fallback: the runtime assert stays"; the binary prints 99 |
| control | the same contract broken by the tail value, no handler | "ensures failed", rc 134 |
| v02, v03 | a `Pragma.Verify` module calls that function from a runtime-mode module and uses the result as an index, as a divisor | the caller is `ok`, "2 obligation(s) proved" and "1 obligation(s) proved"; the binary stops with "index out of bounds: 1000000 not in [0, 11)" and "integer division or remainder by zero". v0.2.80 still emits those guards; S6b erases them |
| v11, v12 | the same two programs with an early `return(...)` in place of the handler | the same: 99 is printed; the verified caller's proved divisor is zero |
| v04 | the `Result` twin of v01: the failure is `.Err(e)`, the recovery a `match` arm | the wrong recovery is REFUTED with the counter-example `Err(11)`; the right one is proved |
| v05 | a `Result(i32, AnyError)` function that builds its error with `dyn(Box.new(e))`; its twin with a concrete error enum | subset error at `dyn(...)`; the twin proves 4 obligations |
| v07 | a `Result(i32, AnyError)` consumed, forwarded and recovered from | all proved |
| v06 | `match(f(x), .Ok(v) => v, .Err(e) => return(.Err(e)))`, which is what `try(f(x))` stands for | subset error: "return(...) (an early exit: the walk does not model the returning path)" |
| v06b | forwarding a callee's `Result(i32, Odd)` without naming a variant of `Odd` | solver error: "unknown sort" (F9) |

What they show:

- **The contract layer checks one exit: the body's value.** The lowering is `{ <ret> := (<body>); assert(E); <ret> }` (`src/evaluator/builtins/contracts.yo:1109`). An early `return` and an `unwind` both leave another way. That is F8, and its two halves have different repairs.
- **The `return` half is local.** Everything needed is inside the function: each `return(v)` is a path that owes the `ensures` at `v`. The verifier already finds the site and names it. The run-time half is a rewrite inside the wrapper. `try` is this exit, so the repair is a prerequisite of L-1 in every option.
- **The `unwind` half is not local.** The value is produced in another function (the handler literal) and delivered by the flag protocol to a frame chosen at run time. To verify the installer, the verifier has to tie `unwind(v)` in the literal to the installer's `ensures`, and forget everything the callee could reach, because the callee stopped at a point nobody names. L2 as specified does not do this ("handlers stay outside the subset initially"), so the 96 installers in `src/` stay outside it.

```yo ignore
// v04, verified today: the failure is an arm of the contract, and a wrong recovery is refuted
leaf_r :: (
  fn(x : i32, ensures(match(result, .Ok(v) => (v <= i32(10)), .Err(e) => (e > i32(10))))) -> (result : Result(i32, i32))
)(cond((x > i32(10)) => .Err(x), true => .Ok(x)));

clamp :: (fn(x : i32, ensures(r <= i32(10))) -> (r : i32))(
  match(leaf_r(x), .Ok(v) => v, .Err(_) => i32(10))
);
```

**The cost of making each provable** (*Judgment*, the last row most of all):

| To prove | `Result` and `try` | `exn` and handlers |
| --- | --- | --- |
| That the function is in the subset | A concrete error enum: today (p09, v04, v05). `AnyError` consumed or forwarded: today (v07). `AnyError` built: an opaque constructor, S–M (v05). F9: S | L2: size L, about 1,000 verifier lines (K-12) |
| Something about the failure path | Today: it is an arm of the `ensures`, refuted with a counter-example when false (p09b, v04) | Not expressible. L2 lists `throws(P)` as "optional later"; it is not designed |
| The propagating call | Early return as an exit path: M, and general (5,255 `return(` sites in 211 `src/` files) | L2's call split |
| The function that recovers | An ordinary `match` (v04, v07) | Outside the subset under L2 |
| The run-time fallback of `verify+` | The assert on every `return`: S | The asserts in the catch branch of codegen, or a rule that an installer has no `ensures` |
| Use inside a specification | Yes, when spec-transparent | Never |
| The handlers of (e) | — | Outside the subset; a protocol specification (Dafny's `yield ensures`, Hazel) is research |
| Total | One to two lane-weeks (E-0b, E-1v). Failure paths are provable, and all of the work is reused by code that has nothing to do with errors | One to two lane-weeks (L2) for the normal path only. Failure paths and installers are open-ended |

*Judgment.* "Hard for verification" is right, and the reason is structural, not a matter of effort. `Result` puts the failure in the value the contract already describes. `unwind` needs a second kind of postcondition, a model of handlers, and a havoc at every catch, to say less.

### 2.3 std consistency

Text counts on non-test files (`v96-probes/scripts/counts.sh`):

| Measure | `std/` | `src/` |
| --- | --- | --- |
| `exn : Exception` parameters | 54 | 857 |
| `-> Impl(Future(T, IoExn))` results | 182 | 88 |
| `Result` results | about 195 | — |
| `.throw(` sites | 114 | 1,759 |
| `*_exn` twins of a `Result` function | 14 | — |
| Files that use both styles | 6 | — |

- **std is split 236 to 195.** Neither style is the exception. The rule that divides them (`yo-design.instructions.md`, "three blessed styles", from STD_API_AUDIT D1) sorts by where a function sits, not by how it fails: the `io` path throws, a pure transform returns `Result`.
- **So the two meet wherever a program does both.** Reading a file and parsing it needs `parse_exn` (the twin), or `match(parse(s), .Ok(v) => v, .Err(e) => exn.throw(dyn(Box.new(e))))`, or a handler in a wrapper function. `std/encoding` exports `decode` and `decode_exn`, `parse` and `parse_exn`, `to_utf8` and `to_utf8_exn`.
- **The seam has needed rules of its own.** A stream "does not throw" and puts the failure in the item (a third rule, in `yo-design`); `ASYNC_LINES_NEEDS_A_NONTHROWING_READ` exists because `Reader` throws; an unwound task's error is lost at `JoinHandle.await`, which returns `.None`.
- **L-1 is adopted.** From v0.2.83 propagation has two spellings, `f(x, exn)` and `try(f(x))`, and a model picks by policy.
- **Under VERDICTS-95's path** std is consistent only if E-2 passes, and the language then keeps a second mechanism that std has agreed not to use.
- **Under (c)** the rule has two rows: a failure is `Result(T, TypedError)`; an absence is `Option(T)`. std's error enums exist already (`IoError`, `NetError`, `TlsError`, `HttpError` and 22 more), so E-3 types the `io` path directly instead of starting at `AnyError`.

## 3. Differentiation if deleted

| What Rust lacks | After deletion |
| --- | --- |
| A verifier in the language: contracts, the Z3 pipeline, default-on planned | Stronger. A fallible function can state its failure path, and the verifier reads it as data. Today a function with an `exn` parameter is outside the subset (p09): 54 in `std/`, 857 in `src/` |
| Explicit capabilities as interface values: `io : Io`, allocators by argument, no ambient authority, `yo effects` | Unchanged. It never depended on `ctl`. A signature says what a function can do (its parameters) and how it can fail (its result) |
| A toolchain written for models | Stronger by one row: `io::Result<T>` maps to `Result`, and the pack stops teaching the opposite |
| Comptime, no macros | Unchanged |
| Origins without lifetime annotations, no `Pin`, a borrow across an `await`, allocation-free async | Unchanged; AFA gets simpler (§6) |
| Readable C11, one `yo.c`, `--allocator fixed`, wasm | Better: no flag test after calls, and error paths are straight C |
| Handlers | Gone as a badge. It was half true (VERDICTS-94 §1) |

*Judgment.* Yo's niche is verified systems code written by models. A feature that is outside the verifier's subset by design, in the idiom models have seen least, is differentiation away from the niche. Being like Rust where Rust is liked costs nothing.

**Do handlers or generators stay feasible?** Yes.

- What (e) needs is not today's mechanism: AFA frames (AFA-3, AFA-7), origins and second-class closures (O5, O10, P4), and a delimiter expression. All of it proceeds without `ctl`.
- **Cheaper or costlier after deletion?** The compiler work is slightly cheaper: frames never interoperate with the thread-local flag, and H-1's rewrite of the tree's catch sites and H-3's deletion of the flag protocol have nothing left to do. What costs more is the roughly 1,000 front-half lines, if the design wants a `ctl` type former again. *Judgment:* within one lane-week either way.
- **Which part.** Generators: a `gen` block and `for`. VERDICTS-95's audit calls them "the clearest gain"; `yield` is a high-prior idiom; Dafny's `yield ensures` is a known contract form; they need no handler record and no capability. A handler that names its continuation has the lowest prior and no verification story, and is revisited only when a program asks for it.
- **When.** Not before AFA-7 and E-5, so v0.2.88 at the earliest. File the question now (§8), with this entry condition: VERDICTS-95's H-0 restricted to generators (a model, the benchmarks, the authorship eval), plus a contract form on day one.

## 4. Ranked

| Rank | Path | Complexity kept | Verification | std | Differentiation | Confidence it is right (*Judgment*) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | **(c) delete; `Result`, `try`, interface values; generators a later question** | ~2,450 lines, then ~355; no mechanism defect class | One to two lane-weeks of general work; failure paths provable | One mechanism | The verifier, capabilities, the toolchain; no badge | 75% |
| 2 | (d)+(e) per CAPABILITIES_AND_HANDLERS | ~5,000 lines until H-3, then a larger mechanism | `Result` where the pilot moves errors; handlers outside the subset | One in std if E-2 passes; two in the language | Large if H-3 lands (50% by v0.2.90) | 13% |
| 3 | (b2) exceptions only | ~4,700 lines; the drop class stays | Needs L2; installers outside | Two | Small | 8% |
| 4 | (d) in full, no (e) | ~5,000, plus ~1,000 in the verifier | Needs L2 | Two | Small | 3% |
| 5 | (a) keep as is | ~7,100; two S1s | — | Two | A claim that is half true | 1% |

## 5. In-flight work, decided

| Item | Decision | Why |
| --- | --- | --- |
| **ctl-resume PR A** (E0627, READY) | **Merge in v0.2.81.** It is the last mechanism fix | It closes an S1 in shipped compilers by rejecting programs. It is evaluator-only and emit-identical. VBD rows 9 and 10 rely on it (VERDICTS-89 §5). It also files the `-> never` issues and the parked question |
| **PR B** (no fall-through, in Tier 1) | **Merge after the v0.2.81 cut, only if its Tier 1 is green as it stands. Otherwise close the branch** | The bug is an abort, not undefined behaviour. The PR touches 51 files and sweeps 87 handler tails in `tests/internal`, which cannot be run locally, so it stays away from the cut. No further work goes into it |
| **F1–F7** | **None is fixed.** Each doc gets one line: "Not fixed: `ctl` and `unwind` are deleted (ERRORS_AS_VALUES E-5)". They move to `issues/retired/` with E-5 | The census below. VERDICTS-94's E-0b (catch by identity, `ctl` is not `fn`) would change the emitted C of every program, in the files AFA-2 is about to edit, for no site in the tree |
| **F8** (new, §2.2) | **Fixed in v0.2.82, as a contract fix** (E-0b) | The `return` half is a general bug and `try` depends on it. The `unwind` half is closed by a rule: a function that installs an unwinding handler may not carry an `ensures`. No definition in `src/`, `std/` or `tests/` has both |
| The other open mechanism issues: the Windows heap corruption (S2), the unwinding closure's temp (S2), the unwound task's locals (S2), the conditional-unwind leak (S3), the shared-cell diagnostic (S3), the two bundle issues | **Documented only**; retired with E-5 (the bundle issues with E-6) | The maintainer's rule. E-3 removes the throwing `fs` path that the Windows issue needs |
| `issues/fixed/2026-10-24-a-construction-passed-to-an-unknown-effect-callee-escapes-the-borrow-assert.md` (S1) | **Fixed by lane A, as planned** | It is not a `ctl` bug. "Effect" there is the mutation summary; the doc never mentions `unwind` or a handler. K-9 listed it by its title |
| VERDICTS-89 findings 2 and 3 (`-> never`) | **Fixed on their own, as filler** | Finding 2 reproduces with a plain `fn(code : i32) -> never` value in statement position (v08): the same `void _eu_N = …` in the C. They are general bugs |
| The parked question, `issues/retired/2026-11-27-a-non-resuming-operation-is-ctl-returning-never.md` | **Answered "not adopted: the operation is deleted".** It arrives with PR A and moves to `issues/retired/` in the adoption PR | VERDICTS-94 §6 |
| `issues/questions/`: `2026-10-14-effect-operation-contracts`, `by-value-effect-rows-with-ctl-carrying-handlers`, `with-lock-and-with-permit-cannot-see-an-unwind`, `2026-10-23-should-a-test-whose-unwind-escaped-the-body-fail` | **Retired in the adoption PR**, each with one line | Each asks how the mechanism should behave. With errors as values, `with_lock(m, f)` sees `f`'s `Result`, and a test's failure is its result |
| `plans/backlog/CAPABILITIES_AND_HANDLERS.md` | **Moved to `plans/archive/` with a banner, not rewritten.** `plans/reference/ERRORS_AS_VALUES.md` is written now as the plan the roadmap links | The plan is a record of a decision that stood for a day. Its §5 (handlers on frames, T1–T9) is what a generators question starts from |

**The census behind "none is fixed"** (`v96-probes/scripts/`, text and bracket structure, no types):

| Question | `src/` | `std/` |
| --- | --- | --- |
| Handler installs | 97 (96 bound to a name; 1 inline, which panics) | 1 |
| Uses of a locally installed handler | 152 | 1 |
| Statements that pass a local handler together with another handler (the F1 shape) | 0 | 0 |
| `Drop` impls that install a handler or unwind (the F5 shape) | 0 | 0 |
| Definitions with a contract clause and an `unwind(` (the F8 shape) | 0 | 0 (`tests/`: 0 of 295 contracted definitions) |

- F2, F3 and F6 need a program that moves a handler out of its frame. `src/` and `std/` hold a handler only as an `Exception` parameter, a local or an `IoExn` field.
- The migration must not create the shapes. The tool's adapter binds one handler first and passes only that one, and is never emitted inside a `Drop` impl. E-4's gate re-runs the census on every PR and expects the zeros.
- What is accepted: a user program on v0.2.81–85 can still meet F1 or F5. Both are filed as S1, and the roadmap already withholds the soundness claim while an S1 is open. v0.2.86 closes them by deletion.

## 6. The plan

VERDICTS-94's E-0a to E-5 stands. Five amendments:

1. **No mechanism fixes.** E-0b is no longer "fix F1–F4". It is the contract fix for F8.
2. **The pilot measures; it no longer decides at 3%.** The three concerns are not what it measures. A miss leads to a repair round in the lowering. Only a second miss above 10% reopens the decision.
3. **`try` ships provable.** The verifier work is a named PR (E-1v), so that the day std uses `try`, a contracted function that uses it is in the subset.
4. **AFA-3 carries no unwind into embedded frames.** An `io.async` body that names a handler type, in its row or in a literal, keeps today's cell lowering, the fallback AFA-3 already keeps for cycles. K-8 is not built. AFA-7 deletes that fallback after E-5. The row question (E-6) is answered before AFA-5 declares `BoxFuture(T, E)`.
5. **std takes typed errors at E-3**, where one existing error enum covers a function; `AnyError` elsewhere. `src/` takes `AnyError`.

| PR | Release | Seed | Content | Size, lane | Gate beyond Tier 1 |
| --- | --- | --- | --- | --- | --- |
| **E-0a** | v0.2.81 | no | The adoption PR: every edit of §8 and the three findings of §9. Markdown and `issues/` only, so the docs fast path applies | S | refs check; fmt |
| PR A | v0.2.81 | no | As it stands | — | its own |
| PR B | v0.2.82, after the cut | no | As it stands, if green | — | its own |
| **E-0b** | v0.2.82 | no | A contracted body's `ensures` is asserted on every `return(...)`. An `ensures` on a function that installs an unwinding handler is an error. F10 | S–M, lane E | v01–v03, v09, v11, v12 as fixtures |
| **E-0c** | v0.2.82 | no | Delete the dead effect code (about 1,200 lines; VERDICTS-94 §3) | S | emit-diff identity |
| **E-1** | v0.2.83 | A | L-1, the `try(expr)` builtin, with VERDICTS-94 §6's additions: inside a closure or an `io.async` body it returns from that body; `try` on `Option`; the conversion through `From` by value | M | L-1's |
| **E-1v** | v0.2.83–84 | no | Verifier: an early `return` (and so `try`) is an exit path that owes the `ensures`. F9. `dyn(Box.new(e))` at an `AnyError` slot is an opaque value | M, lane E | v04–v07 as `tests/spec` fixtures; a contracted function using `try` proves |
| **E-2** | v0.2.83, on a dev-built compiler | — | The `yo fix --errors-as-values` migration. The pilot as prepared PRs: `std/fs`, `src/build-runner.yo`, `src/lsp/`. The measurement: stage-2 `check ./src` wall and RSS, `yo.c` size, `-O0 check ./src` on the default stack, target within +3%. The evals run, as input to the pack | L | **Miss:** one repair round in v0.2.84 (the temporaries of `try` at `-O0`, the return of a `Result`). **Second miss above +10%, or the `-O0` stack:** reopen with (b2) |
| **E-6** | a question, filed in E-0a, answered by v0.2.84 | — | With every row `Io`, does `Future(T, E)` keep a row? *Judgment:* no (70%). It deletes bucket B | — | decided with the AFA lane |
| **E-3** | v0.2.84 | B | std flips: no `exn` parameter, `Result(T, TypedError)`, `Future(Result(T, E), Io)`, `IoExn` and the 14 `*_exn` twins deleted. Tests, cli-cases, docs and the pack in the same series. It does not wait for a pilot miss's repair: std's cost is not the compiler's | L | develop's battery; cli-diff; `markdown-yo` rebuilt |
| **E-4a–d** | v0.2.84–85 | B | `src/` by directory, as VERDICTS-94 §7 | L | fixpoint and a time/RSS row per PR; the census zeros |
| **E-5** | v0.2.86 (v0.2.85 if E-4d is early; it needs no seed) | no | Delete `ctl`, `unwind`, `Exception`, `ResumableException`, the control-bound rules, the flag protocol, the value buffer, the unwind catch in state machines, the registry's unwind half, `tests/algebraic-effects.test.yo`. The open docs move to `issues/retired/` | M | fixpoint; C size and stage-2 time table; a hello-world has no flag test |

By release, beside the two plans it touches:

| Release | Errors as values | ALLOCATION_FREE_ASYNC | Verification |
| --- | --- | --- | --- |
| v0.2.81 | E-0a; PR A | AFA-0 | SPEC_AND_PROOF PR 1a, 1b; S2 |
| v0.2.82 | PR B; E-0b; E-0c | — | E-0b is lane E's |
| v0.2.83 | E-1; E-2 | AFA-1, AFA-2 | E-1v; `logic` and `lemma` |
| v0.2.84 | E-3; E-4a, E-4b; E-6 answered | AFA-3 with no unwind in embedded frames; AFA-4 | S3 starts on modules E-3 has converted |
| v0.2.85 | E-4c, E-4d | AFA-5, AFA-6: std's async files change once more, after E-3 | — |
| v0.2.86 | E-5 | AFA-7, after E-5 | — |
| v0.2.88 or later | the generators question | — | — |

- **v0.2.81 does not slip:** E-0a is documents, and PR A is READY.
- **Against AFA.** If E-5 slips past AFA-7, AFA-7 waits for it. If the AFA lane finds the fallback costs more than porting today's catch as it is (VERDICTS-94 §6), it ports; either way nothing new is designed for `unwind` in the embedded protocol. *Judgment:* 65% that the fallback is the cheaper one.
- **Against the spec/proof split.** S3 proves std bodies after SPEC_AND_PROOF PR 4, which is E-3's release, so a std contract is written once, against a `Result` signature. S3 writes no contract on an `exn`-taking function. DEFAULT_ON_VERIFICATION S5's "exceptions as exit paths" becomes "early return as an exit path" (E-1v). SELF_VERIFICATION's L2 is withdrawn; its 13.7% row is served by E-4.
- *Judgment:* 7–8 lane-weeks in all, most of it gate time.

## 7. Naming and docs in the meantime

Two rules, both already the maintainer's: never "algebraic effects", and docs describe only the current language. So until E-3 and E-5 the pages describe `ctl` and `unwind` accurately, stop advertising them, and say nothing about removal. Steering goes where agents take instructions: `yo-design.instructions.md` and `AGENTS.md`.

- **Now (E-0a).**
  - README: "Explicit capabilities and async/await: I/O, allocation and failure are parameters of the functions that use them; async is a compiler transform over the `Io` interface on a single-threaded event loop." It is true once IO-1b lands in v0.2.81, and stays true.
  - ROADMAP positioning: "…and adds explicit capabilities, comptime and a built-in verifier."
  - `ALGEBRAIC_EFFECTS.md` keeps its file name until E-5 deletes it: a rename now is two renames in four releases. Its title becomes "Handlers: `ctl` and `unwind`". Its first paragraph says what is true: a handler is a function passed as a parameter; `return(value)` answers the call; `unwind(value)` ends the function that built the handler with `value` as its result; no continuation is captured.
  - The pack is unchanged: std's `io` path takes `exn` until v0.2.84 and `try` does not exist yet, so the pack still has to teach both.
- **At E-3.** `ERROR_HANDLING.md` is rewritten around `Result`, `try`, the `Error` trait, `From` and `AnyError`. The pack's error and async sections follow. The handlers page shrinks to the language feature.
- **At E-5.** The handlers page is deleted in both languages, with no history section. `CAPABILITIES.md` holds what is still true: a signature is its capability list, a callee cannot use what it was not handed, `yo effects` reads it without bodies. README: "Explicit capabilities: I/O, allocation and failure are in every signature (`io : Io`, an allocator argument, a `Result`), and `yo effects` reports them."
- **One change from VERDICTS-94 §9.** `ctl` and `unwind` become ordinary unbound names, with no special E0401 help. A help line for a removed feature is history. Add one only if the evals show models writing `unwind`.

## 8. The edits for adoption (E-0a)

Plans:

1. `git mv plans/backlog/CAPABILITIES_AND_HANDLERS.md plans/archive/`. Its status block becomes a banner: archived 2026-11-28, superseded by VERDICTS-96 before anything was built; `ctl` and `unwind` are deleted (ERRORS_AS_VALUES); §5 is the record a generators question starts from. Its relative links are re-pointed.
2. New `plans/reference/ERRORS_AS_VALUES.md`: §6 of this verdict, the rewrite rules and the interoperation of VERDICTS-94 §4 (c), the tool's three invariants (§5), the measurement, the orders against AFA and the verifier.
3. `plans/ROADMAP.md`: line 12, "adds algebraic effects" becomes "adds explicit capabilities". Lane A's `ctl`/`unwind` sentence becomes: "`ctl`/`unwind` deleted, errors are values ([`ERRORS_AS_VALUES`](reference/ERRORS_AS_VALUES.md)): `try` in v0.2.83, std in v0.2.84, the compiler in v0.2.84–85, the mechanism out in v0.2.86." The date.
4. `plans/README.md` line 84: the lane A link.
5. `plans/backlog/POST_VBD_PLAN.md` lines 285–292: the "Capabilities and handlers" paragraph is replaced by the release table of §6.
6. `plans/backlog/STD_RUST_ALIGNMENT.md`: L-1's row gains the three scope additions and "the keystone of ERRORS_AS_VALUES"; the class-D row for `exn : Exception` / `Future(T, IoExn)` is marked "becomes an alignment at E-3".
7. `plans/backlog/ALLOCATION_FREE_ASYNC.md`: §1 "Abort and `unwind`" and "Effect bundles"; the AFA-3 row (no unwind in embedded frames; a body that names a handler type keeps the cell lowering); the AFA-5 row (E-6 answered first); the AFA-7 row (after E-5).
8. `plans/backlog/DEFAULT_ON_VERIFICATION.md`: the S5 row, "exceptions as exit paths" becomes "early return as an exit path (ERRORS_AS_VALUES E-1v)"; §3.1 item 3 gains "S3 takes an `io`-path module after E-3 converts it".
9. `plans/backlog/SELF_VERIFICATION.md`: lever L2 is marked withdrawn; the 13.7% row points to E-4; the lever order at line 532.
10. `plans/backlog/IO_INTERFACE_AND_STD_RUNTIME.md` line 161, "The effect row `E : Type.Struct` is unchanged": a pointer to E-6.
11. `plans/backlog/ASYNC_LINES_NEEDS_A_NONTHROWING_READ.md`: its status says it dissolves at E-3 (`read_line` returns a `Result`).

Issues:

12. The seven `issues/2026-11-28-*.md` docs (F1–F7): the "closed by K-n" line and the path to the moved plan are replaced by the line of §5. `scripts/check-issue-refs.sh` fails on the old path otherwise.
13. The seven other mechanism issues of §5: the same line.
14. Three new docs with their probes as repros (§9).
15. To `issues/retired/`, each with its answer: the four question docs of §5 now, and the `-> never` question once PR A has merged.
16. Two new question docs with a `## Recommendation`: `2026-11-28-does-future-keep-an-effect-row.md` (no; by v0.2.84) and `2026-11-28-generators-on-frames.md` (not before AFA-7 and E-5; the entry condition of §3).

Instructions and docs, both languages where a page has two:

17. `.github/instructions/yo-design.instructions.md`: the "std error handling" table gains the rule "no new `exn` parameter and no new `ctl` type in `std/` or `src/`; a new fallible API returns `Result(T, TypedError)` on any path". The "Algebraic effects" heading (line 192) becomes "Handlers (`ctl`, `unwind`)".
18. `.github/instructions/c-codegen.instructions.md` line 343 and `debugging.instructions.md` line 114: the same wording.
19. `AGENTS.md` line 97: the bullet is titled "Handlers (`ctl`/`unwind`; being deleted, `plans/reference/ERRORS_AS_VALUES.md`)". Its text is unchanged.
20. `README.md` line 31 and the same line of `docs/zh-CN/README.md`: §7's sentence.
21. `docs/en-US/` and `docs/zh-CN/`: `ALGEBRAIC_EFFECTS.md` (title and first paragraph); `ASYNC_AWAIT.md` (line 5 and the heading at line 61, "Execution Model: Lazy Start via Algebraic Effects": async is a compiler transform); `ERROR_HANDLING.md` (lines 5 and 14); `INDEX.md` (line 75); `MEMORY_SAFETY.md` (line 27); `CTFE.md` (line 415); `ADVANCED_TYPES.md` (line 238, en-US).

Not edited now: `pack/context.md`, `src/` comments and identifiers, `SPEC_AND_PROOF.md`. The coordinator's note "Effects kept: capabilities and handlers" is superseded.

## 9. Findings to file (seen in passing; I filed nothing)

8. **F8 (S1, a false proof): a run-time `ensures` is checked only on the body's value.** An early `return(v)` (v11: `clamp_early(50) = 99` under `ensures(r <= i32(10))`) and a handler's `unwind(v)` (v01) both skip it. A verified caller assumes the contract (D10) and proves an index or a divisor from it; the proved check fails at run time (v02, v03, v12). Under `Pragma.VerifyOrAssert` the report says "the runtime assert stays" (v01c). Root: the lowering `{ <ret> := (<body>); assert(E); <ret> }` (`src/evaluator/builtins/contracts.yo:1109`). The verifier side of the early return was fixed on 2026-10-23 (`issues/fixed/2026-10-23-the-verifier-walk-ignores-an-early-return.md`); the run-time side was not.
9. **F9 (S2): a verified function that receives a `Result(T, E)` with a user enum `E` from a callee, and names no variant of `E`, gets a solver error.** "invalid datatype declaration, unknown sort '__yo_denum_decl_…_Odd_…'" (v06b: forwarding the bound error, returning the callee's result unchanged, and recovering to a plain value all fail; rebuilding `.Err(.Odd)` proves). Root, inferred from the message and not read in `encode.yo`: the `Result` datatype is declared before its payload's sort.
10. **F10 (S2): a bare variant at the tail of a block body is not inferred when the function has an `ensures`.** "Failed to infer enum variant type" at `.Ok(y + i32(1))` (v10c); without the `ensures` (v10), or with an expression body (v04), it is accepted. Root, inferred from the same lowering: the wrapper binds the body with `<ret> := (<body>)` and passes no expected type.

Two corrections to docs that exist or arrive with PR A:

- VERDICTS-89 finding 2 is not `ctl`-only (v08). Its issue doc should say so, and stays open.
- `issues/fixed/2026-10-24-a-construction-passed-to-an-unknown-effect-callee-escapes-the-borrow-assert.md` is not a mechanism issue (§5).

## 10. Maintainer summary

My final answer is to delete `ctl` and `unwind` and make errors values (`Result`, `try(expr)`, typed error enums), at about 75% confidence. VERDICTS-95's "keep" rested on differentiation as the tiebreaker, and with complexity, verification and std consistency weighed as you now weigh them it is not close. Complexity: the cost is the exception half (about 2,600 lines for `unwind`, drops on unwind paths, frame-bound checks and unwind through async, with ten findings in two days of probing); keeping it sound costs eight to thirteen PRs, and making it worth keeping means a research-grade handlers project that reuses about 1,000 of today's 7,100 lines. Verification: a contract speaks about the value a caller receives, and `unwind` hands a value to a different function than the one called. In a probe for this verdict a verified caller proved an index and a divisor from the contract of a function whose handler unwinds a value that breaks it, and the proved check failed at run time, while the `Result` twin is refuted with a counter-example. `Result` is not free either: an early `return`, which is what `try` is, also skips today's run-time contract check and is outside the verifier's subset, but that is one to two lane-weeks of general contract and verifier work that 5,255 `return` sites in the compiler need anyway. std: 236 signatures fail through a handler and about 195 through a `Result`, and 14 functions are exported twice (`parse` and `parse_exn`) to bridge them; after deletion there is one way. Yo stays different from Rust where Rust is weak: a built-in verifier that can now read every failure path, explicit capabilities as interface values (`io : Io`, allocators by argument, no ambient authority), comptime, a toolchain for models, and allocation-free async without `Pin`. Generators, the one part of real handlers the audit found clearly valuable, need none of today's mechanism and become a question of their own after AFA-7. In flight: merge ctl-resume PR A now, and PR B after the v0.2.81 cut only if it is already green; fix none of F1–F7 (a census finds no statement in `src/` or `std/` that can reach F1, F4 or F5) and retire them when the mechanism goes; fix one new finding, the contract check that an early `return` skips, because `try` depends on it; archive CAPABILITIES_AND_HANDLERS and write ERRORS_AS_VALUES. Schedule: documents only in v0.2.81; the contract fix and the dead code in v0.2.82; `try`, its verifier support and the measured pilot in v0.2.83 (the pilot now tunes the lowering, and reopens the question only on a miss above 10%); std in v0.2.84 with typed errors; the compiler in v0.2.84–85; the mechanism out in v0.2.86, with AFA-3 carrying no unwind into embedded frames. The docs stop saying "algebraic effects" now and say "explicit capabilities".

## Probes

`~/Workspace/Yo-wt/v0273/fable/v96-probes/`, v0.2.80 with its bundled std and Z3 5.1.0. `scripts/run_probes.sh` re-runs everything into `run.log` (the `rc` it prints after a run is the pipe's; an abort is rc 134 when run directly). Binaries and emitted C were deleted after the runs. The exported tree was deleted too; `git -C ~/Workspace/Yo archive 06c6306f3 src std tests docs plans pack README.md AGENTS.md issues .github/instructions scripts/bench | tar -x -C v96-probes/tree` restores what the census scripts read.

| Probe | Shape | Result |
| --- | --- | --- |
| v/v01 | an installer with `ensures(r <= i32(10))`; its handler does `unwind(i32(99))` | verify: subset error at the handler literal; runtime mode prints 99 (F8) |
| v/v01b, v01c | the same under `Pragma.Verify`, under `Pragma.VerifyOrAssert` | no binary (subset error); "the runtime assert stays", prints 99 |
| v02/ctl_plain | the contract broken by the tail value, no handler | "ensures failed", rc 134 |
| v02/main + lib | a `Pragma.Verify` caller indexes an 11-element array with the installer's result (ASan build) | `ok`, 2 obligations proved; "index out of bounds: 1000000 not in [0, 11)" |
| v03/main + lib | the same with the result as a divisor | `ok`, 1 obligation proved; "integer division or remainder by zero" |
| v/v04 | the `Result` twin of v01 with a wrong and a right recovery | REFUTED with `Err(11)`; proved |
| v/v05 | `Result(i32, AnyError)` built with `dyn(Box.new(e))`; a concrete-enum twin | subset error; 4 obligations proved |
| v/v06 | an early `return(.Err(e))` from a `match` arm in a contracted function | subset error: "the walk does not model the returning path" |
| v/v06b | four ways to pass on a callee's `Result(i32, Odd)` | three solver errors; the one that rebuilds `.Err(.Odd)` proves (F9) |
| v/v07 | `Result(i32, AnyError)` forwarded and recovered from; the source is `assumed()` | both proved |
| v/v08 | a `fn(code : i32) -> never` parameter called in statement position | check OK; invalid C: "variable has incomplete type 'void'" |
| v/v09, v11 | a run-time `ensures` and an early `return(...)` that breaks it | no assert: `err 500`, `clamp_early(50) = 99` (F8) |
| v12/main + lib | v03 with the early-return callee | `ok`, 1 obligation proved; "integer division or remainder by zero" |
| v/v10, v10b, v10c | a bare `.Ok(...)` block tail: labelled result; after an early return; with an `ensures` | accepted; accepted; "Failed to infer enum variant type" (F10) |
| scripts/census_f1.py, census_f1_lines.py, census_f1_strict.py | the F1 and F5 shapes in `src/` and `std/` | 97 and 1 installs; 0 statements; 0 `Drop` impls (one false positive in `main`, read by eye) |
| scripts/census_contract_installer.py | definitions with a contract clause and an `unwind(` | 0 in `src/`, `std/`, `tests/` |
| scripts/counts.sh | the text counts of §2.3 | the table there |
