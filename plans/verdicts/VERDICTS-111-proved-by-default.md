# VERDICTS-111 — proved is the default at S7: every function is `ok` unless it contains `unsafe(...)`, and no pragma says otherwise (D15) (Fable 5.2, 2026-12-11; revised the same day)

Status: the verdict as delivered, then revised. The maintainer adopted VERDICTS-110 and asked: "I thought we wanted to enforce all function to have specs. So shouldn't `Pragma.Proved` be the default behavior? … I want it the default in the future. … But I am also not sure about its performance if we enforce prove by z3." This verdict designs that end state, its gates, its cost and its schedule after v0.3.0, which is cut right after S6c.

**Adopted 2026-12-11, as revised and made final.** The decisions are the maintainer's (maintainer, 2026-12-11): no verification pragma; a function that contains `unsafe(...)` skips proving, and `yo unsafe-report` lists it; the flip waits, with no list, for `std/` and `src/` to be clean (S7 at about v0.6.0; M3 a gate, M4 the last one); a test file is run, not proved; `assumed()` stays, on unsafe functions only; a solver give-up at the budget fails the build at S7 (D2 reversed); overflow stays a kept guard outside `ok`. `Pragma.AllowUnsafe` is deleted before the freeze (maintainer, 2026-12-11): [`VERDICTS-112`](VERDICTS-112-delete-allow-unsafe.md) designs the deletion and replaces this verdict's keep-section, and step UW lands as its UA-A and UA-B. The edits of "Plan and ROADMAP edits" are applied: the new plan `plans/backlog/PROVED_BY_DEFAULT.md` (listed in `plans/README.md`), D15 and the D2 clause in `plans/backlog/DEFAULT_ON_VERIFICATION.md`, `plans/backlog/SELF_VERIFICATION.md`, AGENT_ONLY_POSITION's RV-1, `plans/ROADMAP.md`, and the registry rows in `plans/DECISIONS.tsv`. The UW edits to `plans/reference/MEMORY_SAFETY.md` and the user docs land with UW, because docs describe only current features. The finding is filed: `issues/fixed/2026-12-11-yo-unsafe-report-misses-unwrapped-raw-operations.md`. The probes are inlined in the appendix; the solver-timing logs stay out of the tree, and "The tail" quotes their numbers. Below, the verdict as delivered and revised.

**Revised 2026-12-11, to three statements the maintainer made after reading the first text.** "I still think we should make Pragma.Proved the default." Then: "Or we just dont have such Pragma at all. An unsafe automatically skip proving. And unsafe-report report them." Then: "I suggest we drop pragmas like Proved and SkipProofs." The first text gave the default four exceptions (a function holding `unsafe(...)`, a baseline line, a `SkipProofs` module, a test) and kept both pragmas. This text has no verification pragma and no list: a function is proved unless it contains `unsafe(...)`. Three answers of the first text were confirmed and stand: a solver give-up fails the build, overflow stays a kept guard, and M3 gates the flip. Sections marked *Revised* or *New* changed. The measurements, the timeout rules and the cost projection did not.

**Final, 2026-12-11.** The maintainer decided the three points this revision raised. "Wait, no list": the lenient default stays until `std/` and `src/` are clean, the flip deletes nothing, and S7 targets about v0.6.0; M3 stays a gate and M4 is the last one. A test file is run and not proved. `assumed()` stays, on unsafe functions only. A later question, whether `Pragma.AllowUnsafe` should go too, was answered here with "keep it"; the maintainer decided the same day to delete it, and [`VERDICTS-112`](VERDICTS-112-delete-allow-unsafe.md) designs the deletion and replaces that section.

Fact base: `origin/develop` `10b987a4d`, read. **measured** = run today with the installed `yo 0.2.86`, its bundled std, the fixtures of tag `v0.2.86` and Z3 5.1.0, on the 32-core box at load 4 to 6; or counted on that commit. **cited** = another plan's number. *Judgment* = an assessment. Nothing was built and `src/` was not verified: its numbers are projections and say so.

## What changed in this revision

| Part | First text | Now |
| --- | --- | --- |
| The default at S7 | `ok`, or one of four named exceptions | `ok`, unless the function contains `unsafe(...)` |
| The pragmas | `Proved` and `SkipProofs`, both kept | none, in 0.3 or later (VERDICTS-110 as revised) |
| Unsafe code | exempt per function, by a convention | exempt per function, by a token the compiler now requires around every raw operation |
| The baseline | permanent, also for unproved functions | the spec rule's file only (S6c); its name list is deleted at S7 |
| What the solver cannot prove | a waiver line | an explicit run-time check in the source |
| The transition | baselines regenerated at a flip after M3 | no marker: the lenient default stays until the tree is clean, so the flip also waits for M4 |
| Tests | S6a's treatment | a test file is run, not proved |

## Verdict

**Yes. At S7 the lenient fallback is deleted: every function with a body is `ok` or the build fails, except a function that contains `unsafe(...)`, whose contract is asserted at run time and which `yo unsafe-report` lists. No name is introduced for the transition and none is deleted at the flip. Solver cost is not what stands in the way: 95% of std and 97% of `src/` are outside what the verifier can walk.**

| Part | Ruling | Confidence |
| --- | --- | --- |
| The end state | *Revised.* No verification pragma. A function is proved, or it contains `unsafe(...)`. A `*.test.yo` file is run, not proved | 75% |
| What marks a function unsafe | *New.* The token in its body. For the token to be the boundary, the wrap becomes mandatory around every raw operation, and an `unsafe(...)` around none becomes an error | 75% |
| What `ok` covers | Written clauses, the index, division and shift obligations, and each callee's `requires`. Not overflow (confirmed) and not termination | 70% |
| A solver give-up | Fails the build at S7 (confirmed). It reverses D2 for the default | 75% |
| A timeout | One deterministic budget, no automatic retry. The wall-clock backstop is never a verdict | 80% |
| What the solver cannot prove | *New.* The author writes the check: `if(!p, panic(…))`, or a total operation and a `match`. The verifier already ends a path at `panic`, so the fact holds after the branch. No waiver and no list | 70% |
| The transition | *Revised; decided by the maintainer.* **No marker.** The lenient default stays until `std/` and `src/` are clean, and S7 deletes the fallback, at about v0.6.0. M3 stays a gate and M4 is the last one | decided |
| The baseline | *Revised.* Separate, and it stays for S6c. The proof rule never reads it. Its name list is deleted at S7, empty | 75% |
| `assumed()` | *Revised.* Kept. Legal only on a function that contains `unsafe(...)`, for a clause that cannot run. `yo unsafe-report` lists each one | 70% |
| Performance | Affordable inside the subset (measured below). The levers are the walk-skip if a warm run costs over 10%, the budget rule, and the cache restored in CI | 75% |
| The gates | PD1 to PD9, each a number re-derived in CI | 70% |
| Where it lives | A new plan, `plans/backlog/PROVED_BY_DEFAULT.md`. DEFAULT_ON_VERIFICATION ends at S6b and gains one row (D15). SELF_VERIFICATION's ladder is this plan's `src/` lane | 80% |

## What was measured

**Coverage.**

| Fact | Result | Label |
| --- | --- | --- |
| std inside the subset | 100 of 2,135 walked functions (4.7%); 86 `ok`, 81 of them vacuous | cited (VERDICTS-104) |
| `src/` inside the subset | 27 of 939 in a six-target sample (2.9%) | cited (VERDICTS-104) |
| Language test files | `tests/match-guards.test.yo`: 6 of 10 outside. `tests/match-nested.test.yo`: 33 of 40 outside. The tree holds 553 test files | measured |
| First obstacle, three std directories | `string`: 176 of 196 "parameter outside the integer/bool/array subset". `fmt`: 86 of 92 the same. `encoding`: 207 of 238 outside, 0 queries | measured |
| Signature census, std (4,517 `fn(` signatures, bodiless ones included) | a method on `Self` 56.6%; `Option`/`Result` 17.9%; `str`/`String` 11.2%; `Io` or a future 8.0%; `Dyn`/`Impl` 7.9%; a collection 5.5%; a float 3.2%; a closure 1.8% | measured (`sig_census.py`) |
| Signature census, `src/` (8,173) | `str`/`String` 46.1%; `Option`/`Result` 31.5%; a collection 24.5%; `Io` or a future 3.3% | measured |
| Loops | std 736 `while` and 43 `for`, 0 written invariants. `src/` 5,358 and 338 | measured |
| Shared mutable state in `src/` | 1,030 `with_mut(` sites | measured |

**The unsafe surface** (*new*).

| Fact | Result | Label |
| --- | --- | --- |
| Functions whose body contains `unsafe(`, std | 429 of 3,549 function literals with a body (12.1%), in 53 of 183 files. Those files hold 2,349 functions (66%) | measured (`unsafe_census.py`; closures are counted, so totals exceed VERDICTS-104's) |
| The same, `src/` | 89 of 8,119 (1.1%), in 24 of 267 files. `src/verifier/`: 13 functions in 4 of its 5 files | measured |
| `Pragma.AllowUnsafe` | declared by 147 of 183 std files and 111 of 267 `src/` files | measured |
| What the compiler enforces today | Only the wrap on a call to an `extern "c"` function (an error without it). A bare `p.*` and a bare `p.add(usize(1))` in a privileged file pass `yo check` | measured |
| What `yo unsafe-report` sees | For that file: "unsafe(...) sites: 0". It keys on the token and reports sites, not functions (`src/unsafe-report.yo`) | measured; read |
| Operations with no wrap by today's rule | `addr_of(`: 318 sites in std, 106 in `src/`. `asm(`: 2 and 16 | measured |
| A `panic` in the verifier | "The path that reaches a `panic` never continues … the branch it sits in is assumed not taken after the branch" (`src/verifier/vc.yo:5177`) | read |

**Cost inside the subset.** A generated module of 320 contracted functions (1,443 lines: arithmetic, a `cond`, two loops with invariants, an `ArrayList` index, a division, a shift, a call chain), all `ok` under the strict pragma, 840 queries:

| Run | Wall | RSS | Solving |
| --- | --- | --- | --- |
| Solver off (no pragma), `yo check` | 7.3 / 8.3 s | 215 MB | — |
| Strict, cold cache, `yo check` (pool of 32) | 16.9 s (35.7 s CPU) | 218 MB | 749 solved |
| Strict, warm, `yo check` | 8.2 / 9.6 s | 217 MB | all cached |
| Strict, cold, `yo verify --jobs 1` | 47.0 s | 223 MB | 38.6 s, 52 ms a query |
| `--jobs 4` | 26.7 s | 222 MB | 17.1 s (2.3 times faster) |
| `--jobs 16` | 19.7 s | 221 MB | 10.2 s (3.8 times) |
| One body edited | 7.2 s | 225 MB | 839 of 840 cached, 184 ms |
| One contract edited | 7.4 s | 225 MB | 838 cached, 245 ms; the caller's proof is refuted, as it should be |

**The tail.** `tests/spec/fixtures/valid` (92 files, 221 functions, 423 queries, 362 solver processes, `--jobs 4`, run twice), each process timed through a wrapper:

| Fact | Result |
| --- | --- |
| Wall; solver time | 131 / 158 s; 135 / 161 s |
| Per query | median 41 to 46 ms, p90 116 to 142 ms, p99 2.3 to 2.8 s |
| The ten slowest (2.8%) | 87% of the solver time. One query alone: 87 / 112 s, 65 to 69% |
| Budget consumed, 322 queries at the full budget of 5,000,000 | 61.2% use at most 1,000 units; 91.0% at most 200,000; 98.1% at most a quarter of the budget |
| Queries that exhaust the budget | 4 (1.2%). The automatic 20× retry then proves all four, at 5.2, 6.9, 20.3 and 90.3 million units |
| Time per million units | 0.24 to 1.52 s. The 90.3 M query took 87 and 112 s against a 120 s wall-clock backstop |

**Cost at today's coverage: none.** `yo check` against `yo verify` on bundled std: `collections` 18.9 s, 283 MB against 22.0 s, 301 MB; `string` 10.3 against 10.1 s; `fmt` 11.3 against 12.3 s; `encoding` 23.0 s, 298 MB against 24.5 s, 332 MB. No query is sent. Four test files: 7.4 to 10.2 s either way, 0 to 13 queries.

## What marks a function unsafe (*new*)

**The boundary is the token: a function is unsafe when its body contains `unsafe(...)`.** That is the maintainer's rule, and it only works if the token cannot be left off. Today it can: the wrap around a pointer read is a convention, and the report that is meant to list the unproved surface shows nothing for a function that skips it. So one step, UW, makes the wrap the rule.

| Construct | Under UW | Why |
| --- | --- | --- |
| A pointer read or write (`p.*`), pointer arithmetic (`add`, `sub`, `offset_from`) | An error outside `unsafe(...)` | The convention of `std/`, `src/` and `tests/` becomes the compiler's |
| A call to an `extern` or `c_include` function | An error outside it, as today | — |
| `asm(...)` | An error outside it | One token then marks every unproved function |
| `addr_of(x)`, an integer cast to a pointer, a union member read | An error outside it | Each makes an alias or a value that a proof of the same function cannot see |
| Comparing, casting between pointer types, storing and returning a pointer | No wrap | The verifier treats a pointer as an opaque word. Nothing is read through it |
| An `unsafe(...)` with none of the above inside | An error | Otherwise the token is a way to skip a proof |
| A closure or an `io.async` body that contains `unsafe(...)` | Makes the enclosing function or method unsafe | It is an expression of that function (D11a item 3) |
| A function that calls an unsafe function | Ordinary, and proved against the callee's contract | No function colouring (MEMORY_SAFETY) |
| An `extern` or `c_include` declaration | Nothing to prove and no contract (D11a item 7) | No body |
| `Pragma.AllowUnsafe` | Deleted before the freeze (VERDICTS-112). Any file may write `unsafe(...)`; RV-1's count of unsafe functions per module, where a module not listed has 0, is the lock | The maintainer's decision of 2026-12-11 |
| A call that passes a raw pointer (VERDICTS-112, rule P) | An error outside `unsafe(...)` | It replaces the file gate on holding a pointer |
| `assumed()` | Legal only on an unsafe function | Below |

**The whole function, not the wrapped expression.** A raw write can change anything its pointer reaches, so a proof of the code around it would need a model of that. R1 builds one for the raw buffer, and a function it covers stops being skipped.

**May a caller rely on an unsafe function's contract? Yes.** A caller's proof reads a contracted callee's contract and never its body (`_callee_call_term`). What keeps that honest:

1. **A clause that can run is asserted at every return, in every build.** An unsafe function is never proved, so `erase` has nothing to remove from it.
2. **A clause that cannot run needs `assumed()`.** Without it the clause is an error (D14 item 2a: no fallback, no pass). With it the clause is a trusted fact, and that is the whole trusted base. This is why `assumed()` stays: the raw buffer behind `ArrayList` cannot state that a write leaves the other cells alone in a clause that runs.
3. **S2's probes still run:** the contract's satisfiability, and feasibility after each call.
4. **G1b:** RV-2 runs every contracted unsafe function of std on generated inputs under `keep`, with no disagreement; or S3 proves the body and the function leaves the list.
5. **Rule 3 of VERDICTS-110:** `erase` removes no check whose proof rests on a callee's clause until a lifting admits proved or asserted ones, and never on an `assumed()` one.
6. **It is all visible.** `yo unsafe-report` lists functions, not only sites: each unsafe function with its contract, its `assumed()` clauses and whether RV-2 ran it. A caller's `ok` line names the ones it rests on. RV-1 ratchets both counts.

**Size.** 12.1% of std's functions and 1.1% of `src/`'s are unsafe today, before the functions UW will add. No module is split.

## Should `Pragma.AllowUnsafe` go too? (*replaced*, 2026-12-11)

**Decided by the maintainer: it is deleted.** This section said "keep it", because the pragma does three jobs `unsafe(...)` does not: it decides who may hold and pass a pointer, it makes a file safe unless it opts out, and it exempts a file from the `unwrap` ban. The maintainer read that and decided "lets plan to delete AllowUnsafe then".

[`VERDICTS-112`](VERDICTS-112-delete-allow-unsafe.md) is the design. A pointer is safe to hold in any file, and passing one to a function is a raw operation (rule P). RV-1's count of unsafe functions per module replaces the file's permission. The `unwrap` ban goes, and the four methods take a `requires`. Step UW of this verdict becomes its steps UA-A and UA-B, both before the freeze.

## The transition (*revised*)

With no pragma and no list, nothing can carry a function that is safe and not yet proved. So the choice is when the flip happens.

| | A. The flip waits for a clean tree | B. A temporary carrier, flip at M3 |
| --- | --- | --- |
| What it is | The lenient default (S6a) stays. S7 deletes the fallback when every function of `std/` and `src/` is `ok` or unsafe | A list of function names, or a module mark, for `src/`'s unproved functions until M4 |
| Cost | Time: M4 is two to four quarters after M3 by SELF_VERIFICATION's estimate. Until S7 no build fails on a safe function the solver gave up on | A name that ships and is then deleted, which the maintainer has ruled out twice today |
| What holds the gains | RV-1: a package's count of functions that are not `ok` may not rise. std reaches 0 and stays there | The same, plus the hard rule for new code two to four quarters sooner |

**Decided: A** (maintainer, 2026-12-11: "Wait, no list"). The project has no external users, so the only code an early flip would reach is this tree's, and RV-1 already holds this tree. A package that wants the end state today takes a count of 0, which `yo init` can write.

**Why M3 is not the last gate.** "The flip waits for M3" was confirmed against a design that carried `src/`'s remaining debt in a list. With no carrier, a flip at M3 does not build: 244 of `src/`'s 267 modules are outside M3's 23. So M3 stays a gate and M4 is the last one (decided).

**The S6c baseline is a separate rule and stays.** S6c cannot land without it: 8,541 functions owe a spec and 9 have one. The proof rule never reads it. Its name list is scheduled to empty for std by v0.3.2 and for `src/` by v0.4.0 (VERDICTS-104), both before S7, and S7 deletes the list feature. A waiver that cannot be removed by then becomes a shape rule of D11a item 3, decided when std's sweep reports. RV-1's counts stay in the file after S7 (unsafe functions, `assumed()` clauses, `brittle` queries).

**What the solver cannot prove.** The fixtures show 1.2% of queries exhausting the budget. With no waiver, the author closes one with a lemma or an `assert`, or states the check in the code:

```yo ignore
// The division is guarded in the source. The verifier ends the path at `panic`,
// so `d != u32(0)` holds below, and the obligation is proved.
if(d == u32(0), { panic("mix: zero divisor"); });
q := (n / d);
```

It is the lenient mode's kept check, written by the author where the reader sees it.

## Tests (*revised*)

**A `*.test.yo` file is run, not proved:** its `test(...)` bodies and its functions. Its `law`, `lemma` and `logic` definitions are proved wherever they are written, because nothing runs them (VERDICTS-110 D14 items 2a and 2b).

- A test's `assert(f(2) == 4)` would be an obligation, and it is provable only when `f`'s contract already says what the test checks. The test exists because it does not.
- Test helpers are full of `unwrap()` on values the test just built. Proving them costs annotations and finds nothing a failing test would not.
- `yo test` already compiles with `--no-verify`.
- `main`, the docs' examples and the CLI cases are ordinary code and are proved.

So the end state has two things that are not proved: an unsafe function and a test file.

## A timeout under proved-by-default

1. **A give-up at the budget is `unproven`, and `unproven` fails.** The budget is Z3's `rlimit`, so the verdict is a function of the query, the pinned solver and the budget, on every machine. It is cached like any verdict.
2. **The automatic 20× retry goes at S7.** It is where the wall clock comes into reach: the one retried query that used 90.3 M units ran 87 and 112 s against the 120 s backstop, and it is the open `issues/2026-10-25-spec-insertion-sort-flips-to-unproven-under-machine-load.md`. At 5 M units the worst measured query is 7.6 s, 16 times under the backstop. A per-function budget in the signature is not designed until std's proof sweep shows more than 1% of functions that cannot be decomposed.
3. **The backstop is never a verdict.** If it fires, the run fails as `solver-error`, says "rerun", caches nothing and counts nothing. PD5 requires that it does not fire.
4. **A proof that uses more than a quarter of the budget is `brittle`:** counted in every summary, ratcheted by RV-1. `z3_rlimit_used_of` (`src/verifier/z3.yo:884`) already reads the number; the JSON gains `rlimit_used`.
5. **A machine with no solver cannot build** at S7, with one line that names the install. The solver ships with `yo` (SD, G6).

**The cost this accepts.** The verifier's completeness becomes part of what a `yo` upgrade may break: a new pin or an encoding change can turn a proof into `unproven`. Under D2 it cost a kept check. PD5's `brittle` ratchet and a release gate that re-proves std, `src/` and the evals corpus cold under the new binary are the defence. An explicit check is the author's valve.

## Performance: the projection and the levers

Assumptions, all from the tables above: 2 to 5 queries a function (2.6 in the generated module, 1.9 in the fixtures; real loops push it up); 50 to 150 ms of CPU per cold query (52 measured on plain code; the fixtures' bulk is 62, and the tail is capped at 7.6 s once the retry is gone); 1.1 to 2 ms per warm query (measured: 0.9 to 1.3 s over 840); 2.3 times at 4 jobs and 3.8 at 16. *Judgment* throughout.

| | Functions with a body | Queries | Cold CPU | Cold wall, 16 jobs | Cold wall, 4 jobs | Warm, added | Solver off today |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A 320-function project | 320 | 840 | 39 s | 10 s | 17 s | about 1 s | 7 to 8 s |
| std | 3,382 | 7,000 to 17,000 | 6 to 42 min | 1.5 to 11 min | 2.5 to 18 min | 8 to 34 s | about 8 min of per-directory checks (cited) |
| `src/` | 7,702 | 15,000 to 39,000 | 13 to 98 min | 3.5 to 25 min | 6 to 42 min | 17 to 77 s | 261 to 284 s for `check ./src` (cited) |

What this says:

- **The edit loop is free.** One edited function re-solves its own queries, 0.2 s measured. A contract edit adds its callers.
- **A warm run is 6% to 29% on `src/`** without a walk-skip, because every function is re-walked to rebuild queries the cache then answers. S4-3 was measured as not needed at 280 functions. At 7,702 it is PD4's first number.
- **A cold run is minutes, and it recurs** at every solver pin and every encoding change. CI restores the cache between runs (VCACHE-2). A consumer never pays for std (D10).
- **Memory is not the solver's.** RSS moved 1% to 6% in every run here. The 9.33 GB of `yo verify ./src` (2026-09-18, cited) is the cost of loading every module at once, which G3 re-measures at v0.2.90.
- **The tail is a budget decision, not a hardware one.** 2.8% of queries are 87% of the time today, and one retried query is two thirds of it.

Levers, in the order they pay: the query cache with position-independent keys (built, S4-1); the solver pool (built, S4-2); one budget and no retry (S7); the per-function walk-skip (S4-3, SELF_VERIFICATION L8: built when PD4a fails); CI's cache restore (built, VCACHE-2); invariant inference (L7), which removes written invariants and adds no query class.

## The gates for S7 (*revised*)

| Gate | Holds when | Today |
| --- | --- | --- |
| **PD1** the subset is total over safe code | No function without `unsafe(...)` is `outside-subset` or `subset-error`, in std, `src/`, the docs' examples and the CLI cases. A construct the encoder cannot model gets a sound weak encoding (its result unconstrained), never a refusal | std 95.3% outside; `src/` sample 97.1% |
| **PD2** std is clean | *Revised.* Every std function is `ok` or unsafe, and RV-1 holds the count at 0; the unsafe functions number at most today's share (12.1%) and never more than the release before; the spec name list is empty; every `assumed()` is on an unsafe function | 5 non-vacuous `ok`; 429 unsafe; 9 `ensures` |
| **PD3** the compiler is clean | *Revised.* Every function of `src/` is `ok` or unsafe: SELF_VERIFICATION M4. M3 (the front end, `src/verifier/`, `src/types/`) is the rung before it and is confirmed as a gate | M0; 89 unsafe functions |
| **PD4** the cost is bounded | (a) warm, nothing changed: at most 1.10 times the solver-off `yo check`, on std and on `src/`; (b) one function edited: at most 2 s over solver-off; (c) cold: at most 75 ms mean per query at one job on std, and no query over 10 s; (d) RSS at most 1.15 times solver-off, and under G3's cap; (e) `src/` cold at 4 jobs in 45 minutes | (a) 1.12 to 1.16 at 320 functions, inside the run-to-run spread; (b) 0.2 s; (c) 52 to 62 ms outside the tail, one query at 112 s; (d) 1.01 to 1.11 |
| **PD5** verdicts are stable | G5; no backstop firing in ten consecutive develop batteries; `brittle` at most 2% of std's proved queries, and the count never rises | 2 of 322 brittle (0.6%); 4 over budget; one query at 73% to 93% of the backstop |
| **PD6** agents can write it | *Revised.* TD-1's harness with the rule on, against the lenient default: within 5 points on every tier after three repairs; within 15 points on the first attempt, middle tier. The share of obligations closed by an explicit run-time check is reported, and under 30% | not run |
| **PD7** an `ok` is true | G1b, over std's unsafe functions; RV-3a's share of std's `ok` functions with a surviving mutant under a number set at its first run; no vacuous `ok` among functions that owe a spec | 81 of std's 86 `ok` are vacuous |
| **PD8** the solver is there | G6 on every release target | wired |
| **PD9** the token is the boundary | *New.* UW has landed; the functions `yo unsafe-report --json` lists are exactly the functions the verifier skipped, compared in CI; no `unsafe(...)` wraps nothing | a bare `p.*` compiles and is not reported |

**The size of PD1.** The census shares are sizes, not promised gains, since one signature can need several families. In order: strings (L1, v0.2.88 on the roadmap); `Option`, `Result`, enums, struct fields and `&mut self` writes; trees (L3); collections through contracts (L4) and R1; globals (L5); the mutable-place model for `RefCell` (L6); closures and `Dyn`; suspended bodies; floats as uninterpreted values; a pointer as an opaque word. L7 is what makes 6,475 loops tractable.

## Staged schedule (*revised*)

v0.3.0 is cut right after S6c. Stages are gated, and the releases are *Judgment*.

| Stage | Releases | Content | Exit |
| --- | --- | --- | --- |
| **UW** | before the freeze, as steps UA-A and UA-B of VERDICTS-112 (v0.2.92 and v0.2.93) | Every raw operation is inside `unsafe(...)`; an empty wrap is an error; `yo unsafe-report` lists functions; `Pragma.AllowUnsafe` is deleted. It changes what compiles, so it belongs in 0.3's surface | PD9's first two clauses |
| **A. Measure** | v0.3.1 to v0.3.2 | No behaviour change: reports gain `rlimit_used` and `brittle`; RV-1 counts functions that are not `ok` per package, and the count may not rise; an unsafe function is skipped by rule and listed. Beside it, as planned: std's D11a sweep, RV-2 | PD1's, PD5's and PD7's numbers are printed by every develop battery |
| **B. Subset** | v0.3.x | S5 by census share: strings, value enums and struct fields, L3, L4, R1. G1b | std at least 50% inside |
| **C. std clean** | v0.4.x | S6b when G1a, G1b and G2 hold (v0.4.0's theme, unchanged). L5, L6, L7, closures, `Dyn`, suspended bodies. std's count reaches 0 and RV-1 holds it. `assumed()` off an unsafe function becomes an error. SELF_VERIFICATION M1 to M3. PD6's eval | PD2; M3 |
| **D. The compiler** | v0.5.x on | SELF_VERIFICATION M4, module by module, each held by RV-1 as it reaches 0 | PD3 |
| **E. S7** | the first `x.y.0` after PD1 to PD9; the target is about v0.6.0 (decided) | The lenient fallback is deleted: D6's kept-guard rows, the small budget, the automatic retry, the spec name list. No solver is an error. One PR, no seed gate, and no name deleted | — |

**When.** SELF_VERIFICATION estimates M1 at 4 to 6 weeks, M2 and M3 at a quarter each, and M4 at two to four quarters: 4.3 to 6.5 quarters from M1's start. If M1 starts in January 2027, S7 falls in 2028. *Judgment*, from cited estimates that predate every lever.

**Before S7** a package holds itself to the rule with RV-1's count at 0. There is no flag, no pragma and no package switch.

## Plan and ROADMAP edits (*revised*)

- **New: `plans/backlog/PROVED_BY_DEFAULT.md`**, status "DECIDED 2026-12-11 — backlog; UW before the 0.3 freeze, stage A at v0.3.1". Its sections are this verdict's: the boundary, the transition, tests, the timeout rules, PD1 to PD9, the stages. `plans/README.md` lists it.
- **DEFAULT_ON_VERIFICATION §1:** one row, and one clause on D2.

  > | D15 | **After S6b the default becomes proved** (maintainer, 2026-12-11; [`VERDICTS-111`](../verdicts/VERDICTS-111-proved-by-default.md); plan: [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md)). At S7 the lenient fallback is deleted: a function with a body is `ok`, or it contains `unsafe(...)` and its contract is asserted at run time, or the build fails. No pragma and no list exempts a function. A test file is run, not proved. S7 waits for `std/` and `src/` to be clean |

  D2 gains "*Reversed at S7 by D15: a give-up at the deterministic budget then fails the build.*"
- **`plans/reference/MEMORY_SAFETY.md` and `docs/{en-US,zh-CN}/FFI.md`, `MEMORY_SAFETY.md`:** UW. "The `unsafe(...)` wrap is the per-operation audit marker … not a second compiler gate" becomes the rule of the table above.
- **SELF_VERIFICATION:** the status line gains "the ladder is the `src/` lane of PROVED_BY_DEFAULT; M3 and M4 are its gate PD3". D1 ("`verify+` while a module is annotated, flipped to `verify`") is replaced by RV-1's count per module. L8 points at PD4a.
- **ROADMAP:** lane E's sentence ends "…then erase by default, then proved by default ([`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md): measured from v0.3.1; the flip when the tree is clean, not before v0.6.0)". The v0.2.90 or v0.2.91 row gains UW.
- **AGENT_ONLY_POSITION RV-1:** it counts functions that are not `ok`, unsafe functions, `assumed()` clauses and `brittle` queries. "The number of modules with the strict pragma" goes.

## Three points raised by this revision, all decided (maintainer, 2026-12-11)

1. **M3 is not the last gate: decided, "Wait, no list".** With no carrier, 244 `src/` modules do not build at a flip after M3. The flip waits for M4 and targets about v0.6.0.
2. **A test file is a second thing that is not proved: accepted.** The statement "every function except an unsafe one" would otherwise make 553 files prove their own assertions.
3. **`assumed()` stays, on unsafe functions only: accepted.** It is not a pragma: it marks one clause of one unsafe function as trusted, and without it the raw buffer's contract cannot say what the collections' proofs need.

## What would change my mind

- **No carrier.** M2's measured rate (functions proved per lane-week) putting M4's end past 2028. A name list in RV-1's file would then buy the flip earlier, at the price the maintainer ruled out.
- **The whole function is skipped.** RV-1 showing unsafe functions growing where no FFI or buffer work is being done. The fix is then a size cap or a per-function reason in `yo unsafe-report`, not a new exemption.
- **`addr_of` in the wrap list.** UW's sweep showing most of the 424 sites are arguments of calls that are already wrapped. Nothing changes then; if most are not, the list is right and the sweep is larger.
- **The explicit check as the valve.** PD6 reporting over 30% of obligations closed by `if`/`panic`. The default would then prove little more than the lenient one did, and the hard cases need better lemmas, not more checks.
- **Tests not proved.** A class of bug that only a proved test helper would have caught.
- **Overflow outside `ok`.** RV-2 or a field report showing overflow panics as a leading failure class in proved code.
- **No retry and no per-function budget.** More than 1% of std's functions needing over 5 M units after decomposition.
- **The walk-skip.** PD4a holding without it at 7,702 functions.
- **The cold cost.** `src/` cold at 4 jobs passing 45 minutes.

## Findings

- **To file (S3):** `yo unsafe-report` reports "unsafe(...) sites: 0" for a privileged file that reads `p.*` and computes `p.add(usize(1))` without the wrap, and `yo check` accepts the file. `docs/en-US/FFI.md` says the wrap is a convention; the report's help says it lists the sites. UW closes it.
- **Data, for the open issue of 2026-10-25:** the retried `spec-insertion-sort` query uses 90,267,268 of 100,000,000 units and ran 87 s and 112 s in two runs at load 4 to 6. The backstop is 120 s.
- **Data:** `Pragma.AllowUnsafe` is declared by 147 std files, and 53 hold an unsafe function.
- **Data:** `ensures(r(usize(k)) == …)` on an `Array` result label is "call to an uncontracted, untyped callee" (`gen.py`'s first version), while the same clause on a `&mut Array` parameter proves. Worth a line in S5's list.
- **Not measured:** anything on `src/`; RSS at full coverage beyond 1,443 lines; a 4-core machine (the 4-job runs were on 32 cores); how many raw operations are unwrapped today (UW's first run counts them).

## Appendix: the probes

Copied from the verdict's probe directory, which belongs to the coordinator and is not in this repository. `raw.yo` is the reproducer of `issues/fixed/2026-12-11-yo-unsafe-report-misses-unwrapped-raw-operations.md`.

The shell scripts expect a scratch directory `/tmp/v111`, with the generated module in `gen/` and tag `v0.2.86` checked out in `t86/`. The solver path is the one `yo` installs. `z3wrap.sh` stands in for the solver (`YO_Z3_PATH`) and logs one line per process. Its two logs, the two runs over `tests/spec/fixtures/valid`, are summarised in "The tail" and are not kept.

`unw.yo`:

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  (x : Option(i32)) = .Some(i32(1));
  println(x.unwrap());
});
export(main);
```

`hold.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  p := xs.ptr();
  println(p.is_some());
});
export(main);
```

`ext.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ abs } :: extern("c", abs : (fn(x : int) -> int));

main :: (fn() -> unit)({
  println(abs(int(-3)));
});
export(main);
```

`gen.py <n> <Pragma name or none>` writes the generated module (`n = 40` gives 320 functions):

```python
import sys
n=int(sys.argv[1]); pragma=sys.argv[2]
out=[]
if pragma!='none': out.append(f'pragma(Pragma.{pragma});')
out.append('{ ArrayList } :: import("std/collections/array-list");')
for k in range(n):
    a=k+3; b=1000+7*k; c=(k%29)+2
    out.append(f'''
add_{k} :: (fn(x : i32, requires((x >= i32(0)) && (x < i32({b}))), ensures(r == (x + i32({a})))) -> (r : i32))(x + i32({a}));

clamp_{k} :: (fn(x : i32, ensures((r >= i32(0)) && (r <= i32({b})))) -> (r : i32))(
  cond((x < i32(0)) => i32(0), (x > i32({b})) => i32({b}), true => x)
);

count_{k} :: (fn(n : usize, requires(n <= usize({b})), ensures(r == (n + usize({a})))) -> (r : usize))({{
  mut(i) := usize(0);
  while(i < n, {{
    invariant(i <= n);
    decreases(n - i);
    i = (i + usize(1));
  }});
  i + usize({a})
}});

fill_{k} :: (fn(s : &mut Array(i32, 8), ensures(s(usize({k%8})) == i32({a}))) -> (result : unit))({{
  (mut(i) : usize) = usize(0);
  while(i < usize(8), {{
    invariant(i <= usize(8), forall(p : usize, (p < i) ==> (s(p) == i32({a}))));
    decreases(usize(8) - i);
    s(i) = i32({a});
    i = (i + usize(1));
  }});
}});

pick_{k} :: (fn(xs : &ArrayList(i32), i : usize, requires((i + usize({c})) < xs.len())) -> (r : i32))(xs(i + usize({c})));

ratio_{k} :: (fn(a : u32, b : u32, requires(b > u32({c})), ensures(r <= a)) -> (r : u32))(a / (b - u32({c})));

bits_{k} :: (fn(x : u32, s : u32, requires(s < u32({(k%31)+1})), ensures(r == (x << s))) -> (r : u32))(x << s);

both_{k} :: (fn(x : i32, requires((x >= i32(0)) && (x < i32({b}))), ensures((r >= i32(0)) && (r <= i32({b})))) -> (r : i32))(
  clamp_{k}(add_{k}(x))
);''')
names=[f'{p}_{k}' for k in range(n) for p in ('add','clamp','count','fill','pick','ratio','bits','both')]
out.append('export('+', '.join(names)+');')
print('\n'.join(out))
```

`sig_census.py <dir>`, the signature census:

```python
#!/usr/bin/env python3
"""VERDICTS-111: lexical census of function signatures by the type families they mention.
Usage: sig_census.py <dir>. A function counts once per family; test files are skipped."""
import os, re, sys, collections
root = sys.argv[1]
FAM = [
    ("str/String", r"\b(str|String|Rune|Path|PathBuf)\b"),
    ("collection (ArrayList/HashMap/HashSet/...)", r"\b(ArrayList|HashMap|HashSet|BTreeMap|BTreeSet|Deque|VecDeque|OrderedMap|PriorityQueue)\b"),
    ("Option/Result", r"\b(Option|Result)\b"),
    ("Rc/Arc/Box/RefCell/Weak", r"\b(Rc|Arc|Box|RefCell|Cell|Weak|Mutex)\b"),
    ("Io / future / async", r"\b(Io|Future|BoxFuture|JoinHandle|IoFuture)\b"),
    ("closure or fn-typed parameter", r"(\bFn\w*\(|: *\(?fn\(|Impl\(Fn)"),
    ("raw pointer", r"(\*\(|\bptr\b|\*mut|\bc_void\b|\?\*\()"),
    ("float", r"\b(f32|f64)\b"),
    ("Self or self (a method)", r"\b(Self|self)\b"),
    ("Dyn / Impl trait value", r"\b(Dyn|Impl)\("),
    ("comptime / Type parameter", r"\b(comptime|Type)\b"),
]
def sigs(text):
    for m in re.finditer(r"(?:::|:)\s*\(\s*fn\(", text):
        i = m.end(); depth = 1; j = i
        while j < len(text) and depth:
            c = text[j]; depth += (c == "(") - (c == ")"); j += 1
        params = text[i:j-1]
        k = j; depth = 1  # the rest of the fn type up to its closing paren
        while k < len(text) and depth:
            c = text[k]; depth += (c == "(") - (c == ")"); k += 1
        ret = text[j:k-1]
        # drop contract clauses from the parameter text
        params = re.sub(r"\b(requires|ensures|where|decreases)\(", "\x00(", params)
        out = []; d = 0; skip = None
        for ch_i, ch in enumerate(params):
            if ch == "\x00": skip = d
            if ch == "(": d += 1
            if ch == ")":
                d -= 1
                if skip is not None and d == skip: skip = None; continue
            if skip is None: out.append(ch)
        yield "".join(out) + " -> " + ret
tot = 0; fam = collections.Counter(); none = 0; only_int = 0
for dp, dn, fn in os.walk(root):
    for f in fn:
        if not f.endswith(".yo") or f.endswith(".test.yo"): continue
        text = re.sub(r"//[^\n]*", "", open(os.path.join(dp, f), errors="replace").read())
        for s in sigs(text):
            tot += 1; hit = False
            for name, rx in FAM:
                if re.search(rx, s): fam[name] += 1; hit = True
            if not hit: none += 1
print(f"{root}: {tot} fn signatures; {none} ({100*none/tot:.1f}%) mention none of the families (integers, bool, arrays, plain structs by name)")
for name, n in fam.most_common(): print(f"  {n:5d} {100*n/tot:5.1f}%  {name}")
```

`unsafe_census.py <dir>`, the unsafe-function census:

```python
#!/usr/bin/env python3
"""VERDICTS-111 revision: per file, how many functions with a body hold `unsafe(...)`.
Lexical: a function is `(fn(sig) -> ret)(body)`; nested function literals count once each.
Usage: unsafe_census.py <dir>"""
import os, re, sys, collections
root = sys.argv[1]
def close(text, i):
    d = 1
    while i < len(text) and d:
        c = text[i]; d += (c == "(") - (c == ")"); i += 1
    return i
rows = []
for dp, dn, fn in os.walk(root):
    for f in sorted(fn):
        if not f.endswith(".yo") or f.endswith(".test.yo"): continue
        p = os.path.join(dp, f)
        text = re.sub(r"//[^\n]*", "", open(p, errors="replace").read())
        n = u = 0
        for m in re.finditer(r"\(\s*fn\(", text):
            j = close(text, m.end())          # end of the parameter list
            k = close(text, j)                # end of the fn type: `-> ret)`
            if k >= len(text) or text[k:k+1] != "(": continue   # a type, a declaration: no body
            e = close(text, k + 1)
            n += 1
            if "unsafe(" in text[k:e]: u += 1
        rows.append((p, n, u, len(re.findall(r"unsafe\(", text)), bool(re.search(r"^pragma\(Pragma\.AllowUnsafe\)", text, re.M)), bool(re.search(r"\b(extern|c_include)\(", text))))
files = len(rows); fns = sum(r[1] for r in rows)
hold = [r for r in rows if r[2] > 0]
print(f"{root}: {files} files, {fns} functions with a body")
print(f"  files with a function that holds unsafe: {len(hold)}; functions in those files: {sum(r[1] for r in hold)}; of them holding unsafe: {sum(r[2] for r in hold)}")
allu = [r for r in hold if r[2] >= 0.8 * r[1]]
few = [r for r in hold if r[2] < 0.2 * r[1]]
mid = [r for r in hold if r not in allu and r not in few]
for name, g in (("at least 80% of functions hold unsafe (a whole-module SkipProofs)", allu), ("20% to 80% (a split)", mid), ("under 20% (a split of a few functions)", few)):
    print(f"  {name}: {len(g)} files, {sum(r[1] for r in g)} functions, {sum(r[2] for r in g)} holding unsafe")
print(f"  files with extern/c_include and no unsafe-holding function: {sum(1 for r in rows if r[5] and r[2]==0)}")
print("  largest safe remainders:")
for r in sorted(hold, key=lambda r: -(r[1]-r[2]))[:12]:
    print(f"    {r[0]}: {r[1]} functions, {r[2]} hold unsafe")
if len(sys.argv) > 2:
    for r in sorted(hold, key=lambda r: r[0]): print(r)
```

`z3wrap.sh`, the per-process solver timer:

```bash
#!/bin/sh
# Logs one line per solver process: wall ms, exit code, the script's rlimit, verdict word.
for a in "$@"; do last="$a"; done
rl=$(grep -m1 -o 'rlimit[ =:]*[0-9]*' "$last" 2>/dev/null | grep -o '[0-9]*$')
s=$(date +%s%N)
out=$($HOME/.cache/yo/solvers/z3-5.1.0-x86_64-unknown-linux-musl/bin/z3 "$@")
rc=$?
e=$(date +%s%N)
printf '%s\n' "$out"
v=$(printf "%s\n" "$out" | grep -m1 -E "^(sat|unsat|unknown)"); used=$(printf "%s\n" "$out" | grep -m1 -o "(:rlimit [0-9]*)" | grep -o "[0-9]*")
echo "$(( (e - s) / 1000000 )) $rc rl=${rl:-?} used=${used:-?} v=${v:-?} $last" >> "${Z3_WRAP_LOG:-/tmp/v111/z3.log}"
exit $rc
```

`m3.sh`, the cost runs on the generated module (`g40.yo` with `Pragma.Verify`, `g40_none.yo` with no pragma):

```bash
#!/usr/bin/env bash
cd /tmp/v111/gen
export YO_Z3_PATH=$HOME/.cache/yo/solvers/z3-5.1.0-x86_64-unknown-linux-musl/bin/z3
t(){ /usr/bin/time -f "    => %e s wall, %U s user, %M KB" "$@" 2>&1 | grep -E '=>|^verify: [0-9]|error' ; }
echo "--- solver off (no pragma), yo check x2"
for i in 1 2; do YO_CACHE_DIR=/tmp/v111/c-off t yo check g40_none.yo; done
echo "--- strict, cold cache, yo check"
rm -rf /tmp/v111/c-cold1; YO_CACHE_DIR=/tmp/v111/c-cold1 t yo check g40.yo
echo "--- strict, warm, yo check x2"
for i in 1 2; do YO_CACHE_DIR=/tmp/v111/c-cold1 t yo check g40.yo; done
echo "--- strict, cold, yo verify --jobs 1 / 4 / 16"
for j in 1 4 16; do rm -rf /tmp/v111/c-j$j; YO_CACHE_DIR=/tmp/v111/c-j$j t yo verify g40.yo --jobs $j; done
echo "--- one body edited (add_7: x + 10 written as 10 + x), warm otherwise, yo check"
sed 's/^add_7 :: \(.*\)(x + i32(10));$/add_7 :: \1(i32(10) + x);/' g40.yo > g40_edit.yo; diff g40.yo g40_edit.yo | head -4
cp g40.yo keep.yo; cp g40_edit.yo g40.yo; YO_CACHE_DIR=/tmp/v111/c-cold1 t yo verify g40.yo --jobs 4; cp keep.yo g40.yo
echo "--- one contract edited (clamp_7 upper bound), yo verify"
sed 's/^clamp_7 :: (fn(x : i32, ensures((r >= i32(0)) \&\& (r <= i32(1049))))/clamp_7 :: (fn(x : i32, ensures((r >= i32(0)) \&\& (r <= i32(1050))))/' g40.yo > g40_edit2.yo; diff g40.yo g40_edit2.yo | wc -l
cp g40_edit2.yo g40.yo; YO_CACHE_DIR=/tmp/v111/c-cold1 t yo verify g40.yo --jobs 4; cp keep.yo g40.yo
```

`m5.sh`, the test files and `std/encoding`:

```bash
#!/usr/bin/env bash
export YO_Z3_PATH=$HOME/.cache/yo/solvers/z3-5.1.0-x86_64-unknown-linux-musl/bin/z3
cd /tmp/v111/t86
t(){ /usr/bin/time -f "%e s %M KB" "$@" 2>&1 >/dev/null | tail -1; }
s(){ "$@" 2>&1 | grep -E '^verify: [0-9]' | sed 's/ — / | /; s/(0 of the ok vacuous)//' | cut -c1-230; }
for f in tests/spec/verify-straight-line.test.yo tests/spec/verify-match-patterns.test.yo tests/match-guards.test.yo tests/match-nested.test.yo; do
  wc -l < $f | tr '\n' ' '; echo "lines  $f"
  echo "  check (0.2.86: proves a pragma'd file):  $(YO_CACHE_DIR=/tmp/v111/c5w t yo check $f)"
  rm -rf /tmp/v111/c5; echo "  verify cold: $(YO_CACHE_DIR=/tmp/v111/c5 t yo verify $f --jobs 4)"
  echo "  verify warm: $(YO_CACHE_DIR=/tmp/v111/c5 t yo verify $f --jobs 4)"
  echo "  $(YO_CACHE_DIR=/tmp/v111/c5 s yo verify $f --jobs 4)"
done
S=$HOME/.local/lib/yo/v0.2.86/std
echo "std/encoding: check $(t yo check $S/encoding) | verify $(YO_CACHE_DIR=/tmp/v111/c5 t yo verify $S/encoding --jobs 4)"
YO_CACHE_DIR=/tmp/v111/c5 s yo verify $S/encoding --jobs 4
```

`std1.sh <std dirs>`, `yo check` against `yo verify` on the bundled std:

```bash
#!/usr/bin/env bash
export YO_Z3_PATH=$HOME/.cache/yo/solvers/z3-5.1.0-x86_64-unknown-linux-musl/bin/z3
S=$HOME/.local/lib/yo/v0.2.86/std
for d in "$@"; do
  c=$( { /usr/bin/time -f "%e s %M KB" yo check $S/$d >/dev/null 2>/tmp/v111/e.txt; } 2>&1; tail -1 /tmp/v111/e.txt)
  v=$( { YO_CACHE_DIR=/tmp/v111/c-std /usr/bin/time -f "%e s %M KB" yo verify $S/$d --format json --jobs 4 >/tmp/v111/std-$(echo $d | tr / _).json 2>/tmp/v111/e.txt; } 2>&1; tail -1 /tmp/v111/e.txt)
  echo "$d | check: $c | verify: $v"
done
```
