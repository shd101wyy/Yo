# Proved by default

> **Amended 2026-12-19 (maintainer; [`PROOF_KERNEL.md`](PROOF_KERNEL.md)):** the rule stands and its prover changes. S7 waits for the kernel path (K6), not for about v0.6.0. P7's "solver give-up" reads as a search pass stopping at its limit. Stage A keeps RV-1's counts and drops the solver measures (`rlimit_used`, `brittle`). UW, UA-A and UA-B are untouched.

> **Amended 2026-12-21 (maintainer; PROOF_KERNEL K-D7):** `yo verify` and `--proved-checks` are deleted at K0. A report this plan attributes to `yo verify` is `yo check`'s from K6, and `keep` and `erase` return with S6b.

> **Amended 2026-12-22 (maintainer; [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. Stages A to E are all in the 0.3.x series, on [`ROADMAP`](../ROADMAP.md)'s kernel track: each waits for PROOF_KERNEL K6 and its own exit, and none has a release. §9's "Releases" column is edited for that; where the text below says "about v0.6.0" or "by v0.4.0", read "no release".

> **Amended 2026-12-24 (design adviser; [`VERDICTS-136`](../verdicts/VERDICTS-136-prove-and-erase-in-stages.md); PROOF_KERNEL §11):** the builds report what they proved from PROOF_KERNEL's step KR and erase on request from KE, both before K6; S6b (erase by default) has its own gates. S7 is unchanged: it waits for K6. A proof this plan counts is a proof of the obligations generated over YIR (step KY), and the growth of "the subset" is that generator's reach, not the tree walk's.

> **Amended 2026-12-29 (maintainer: "Can we plan K6 S6d and S7 for v0.3.x in roadmap?"):** the stages have releases again, as targets: C ends in v0.3.6, D in v0.3.7 and S7 is v0.3.8 ([`SERIES_0_3`](SERIES_0_3.md) §5). The gates are unchanged, and so is "no list": S7 waits for std and for `src/`.

> **Amended 2026-12-29 (audit of issue #2910):** what `ok` covers is said in one place (P8's row), PD4 and §6 are in the units of Yo's own prover, PD7's vacuity has its two probes, and S7 does not delete the list of functions without a written spec: the proof rule never reads it, and `src/`'s is not emptied in this series.

**Status: DECIDED 2026-12-11 — backlog; UW is built (v0.2.93 to v0.2.95), stage A starts at v0.3.1.**
The maintainer asked on 2026-12-11 whether proving every function should be the default
("I want it the default in the future. … But I am also not sure about its performance
if we enforce prove by z3"). The design, its measurements and the probes are
[`VERDICTS-111`](../verdicts/VERDICTS-111-proved-by-default.md), as revised and made final the same day. This plan takes over where
[`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md) ends (S6b): its D15 points
here. [`SELF_VERIFICATION`](SELF_VERIFICATION.md)'s ladder is this plan's `src/` lane.

Fact base: `origin/develop` `10b987a4d`; measurements with `yo 0.2.86` and Z3 5.1.0 on
2026-12-11 (the verdict's "What was measured"). *Judgment* marks an assessment.

## 1. The decision

| # | Decision (maintainer, 2026-12-11) |
| --- | --- |
| D15 | **After S6b the default becomes proved, at step S7.** At S7 the lenient fallback is deleted: a function with a body is `ok`, or it contains `unsafe(...)` and its contract is asserted at run time, or the build fails. No pragma and no list exempts a function (DEFAULT_ON_VERIFICATION D15) |
| P1 | **No verification pragma**, in 0.3 or later (DEFAULT_ON_VERIFICATION D14). Before S7 a package holds itself to the rule with RV-1's count of functions that are not `ok` at 0; there is no flag, no pragma and no package switch |
| P2 | **The token is the boundary.** A function whose body contains `unsafe(...)` skips proving; `yo unsafe-report` lists it. Step UW makes the wrap mandatory around every raw operation (§2) |
| P3 | **`Pragma.AllowUnsafe` is deleted before the freeze** (UA-A and UA-B of [`VERDICTS-112`](../verdicts/VERDICTS-112-delete-allow-unsafe.md); §3). A pointer is safe to hold; using or passing one is a raw operation; RV-1's count of unsafe functions per module, where a module not listed has 0, is the lock. The `unwrap`/`expect` ban (E0611) goes with it: the four methods take a `requires`, and the existing sites stay run-time asserts counted by RV-1 |
| P4 | **No list, no carrier.** The lenient default stays until `std/` and `src/` are clean; S7 deletes the fallback and no name. M3 is a gate and M4 is the last one; S7 is planned for v0.3.8 ("Wait, no list") |
| P5 | **A test file is run, not proved** (§5) |
| P6 | **`assumed()` stays, on unsafe functions only** |
| P7 | **A solver give-up at the deterministic budget fails the build at S7.** It reverses DEFAULT_ON_VERIFICATION D2 for the default (§6) |
| P8 | **What `ok` covers:** written clauses, the index, division and shift obligations, and each callee's `requires`. Overflow stays a kept guard outside `ok`; termination is not required (FORMAL_VERIFICATION D12). *So "std is proved" and "the compiler is proved" (PD2, PD3) say:* every index, division, shift and `requires` at a call, and each clause that somebody wrote, is proved in a function without `unsafe(...)`. They do not say that a function has a clause, or that an addition cannot trap. Exported functions may owe the second from K6 ([question](../../issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md)); it is settled before v0.3.6's sentence is |

## 2. What marks a function unsafe; step UW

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

## 3. `Pragma.AllowUnsafe` is deleted

The maintainer decided on 2026-12-11 to delete the pragma, and on the open question to
drop the `unwrap`/`expect` ban with it. [`VERDICTS-112`](../verdicts/VERDICTS-112-delete-allow-unsafe.md)
is the design, and its steps carry UW:

- **Holding a pointer is safe in any file.** Reading or writing through one, pointer
  arithmetic, `addr_of`, an integer cast to a pointer, `asm`, a union read, an `extern`
  call and the raw ownership builtins go inside `unsafe(...)`.
- **Rule P:** a call to a function, inherent method or function value whose declared
  signature takes a type that exposes `*(T)` is a raw operation. A type exposes `*(T)`
  when a caller can name the pointer; a struct whose pointer fields are all `_`-private
  exposes nothing. The parameter gate and its opaque-handle list go; `Io` and
  `Allocator` get private fields behind `from_raw`.
- **Rule T:** a trait `impl` for a type that exposes `*(T)` contains no `unsafe(...)`.
- **Safe by default through the ratchet:** RV-1's file counts unsafe functions per
  module, and a module it does not list has 0, so a module's first `unsafe(...)` fails
  the build until that file is edited.
- **`unwrap` and `expect`:** E0611 goes; `unwrap`, `expect`, `unwrap_err` and
  `expect_err` take a `requires`, and the 702 existing sites in non-test files stay run-time
  asserts, counted by RV-1 from S6a and proved or made unsafe by S7.
- **Steps:** UA-A (v0.2.93, moved from v0.2.92; Generation A: the compiler rules, `yo fix --unsafe-wraps`,
  the tree's wraps swept, the pragma accepted and ignored) and UA-B (v0.2.94 and v0.2.95, because its seed must carry UA-A: the 565
  pragma lines, the variant and the registry deleted; `Io`/`Allocator` behind
  `from_raw`; MEMORY_SAFETY, the docs in both languages, the pack, `yo explain`, the
  CLI cases). The freeze moves to v0.2.94.
- **UA-A as built** (v0.2.93). The region is lexical: a raw operation's token lies
  between the parentheses of an `unsafe(` written in the same module
  (`unsafe_gate`, `src/evaluator/memory-safety.yo`), so a caller's wrap admits nothing
  in a generic body. E1001 is the gate, E1002 (an empty wrap) only the lint: it is not
  judged in text evaluated once per instance (a generic function or `impl`, a trait's
  default body), since one instance may need the wrap and another not. Judging the
  union over all instances is UA-B's. A borrow through a pointer is
  `r := unsafe(&p.*)`; only a `*` hop over a raw pointer is exempt from the borrow
  rules there. RV-1's count is its own file, `unsafe-baseline.tsv`
  (`yo unsafe-report <dir> --write-baseline`), which `yo build` checks for the
  building package's modules and std's.
- **UA-B as built** (part 1 in v0.2.94, part 2 in v0.2.95). `Pragma.AllowUnsafe` names no variant: a leftover line is
  E0402, and `yo fix` deletes it; in a fetched dependency's file the help names the
  package and its version instead. The compiler's registry of pragma files is deleted, and
  `yo unsafe-report` no longer counts them. `Io` and `Allocator` have private words, read
  and built through doors (`Io.from_raw`, `Allocator.from_raw`, `raw_ctx()`,
  `raw_vtable()`; VERDICTS-112, "As built"). The raw-pointer flow rule is deleted
  (VERDICTS-133). Left: E1002 over the union of a generic body's instances, the rename
  of the four fields to `_ctx` and `_vtable` once the seed is v0.2.94, and the deletion
  of `yo fix --unsafe-wraps` one release later.

## 4. The transition

With no pragma and no list, nothing can carry a function that is safe and not yet proved. So the choice is when the flip happens.

| | A. The flip waits for a clean tree | B. A temporary carrier, flip at M3 |
| --- | --- | --- |
| What it is | The lenient default (S6a) stays. S7 deletes the fallback when every function of `std/` and `src/` is `ok` or unsafe | A list of function names, or a module mark, for `src/`'s unproved functions until M4 |
| Cost | Time: M4 is two to four quarters after M3 by SELF_VERIFICATION's estimate. Until S7 no build fails on a safe function the solver gave up on | A name that ships and is then deleted, which the maintainer has ruled out twice today |
| What holds the gains | RV-1: a package's count of functions that are not `ok` may not rise. std reaches 0 and stays there | The same, plus the hard rule for new code two to four quarters sooner |

**Decided: A** (maintainer, 2026-12-11: "Wait, no list"). The project has no external users, so the only code an early flip would reach is this tree's, and RV-1 already holds this tree. A package that wants the end state today takes a count of 0, which `yo init` can write.

**Why M3 is not the last gate.** "The flip waits for M3" was confirmed against a design that carried `src/`'s remaining debt in a list. With no carrier, a flip at M3 does not build: 244 of `src/`'s 267 modules are outside M3's 23. So M3 stays a gate and M4 is the last one (decided).

**The S6c baseline is a separate rule and stays.** S6c cannot land without it: 8,541 functions owe a spec and 9 have one. The proof rule never reads it. std's name list empties to waivers for S6d; `src/`'s sweep is not in the 0.3.x series ([`SERIES_0_3`](SERIES_0_3.md) §8), so the list outlives S7 (it read "S7 deletes the list feature"). A waiver that cannot be removed by then becomes a shape rule of D11a item 3, decided when std's sweep reports. RV-1's counts stay in the file after S7 (unsafe functions, `assumed()` clauses, `brittle` queries).

**What the solver cannot prove.** The fixtures show 1.2% of queries exhausting the budget. With no waiver, the author closes one with a lemma or an `assert`, or states the check in the code:

```yo ignore
// The division is guarded in the source. The verifier ends the path at `panic`,
// so `d != u32(0)` holds below, and the obligation is proved.
if(d == u32(0), { panic("mix: zero divisor"); });
q := (n / d);
```

It is the lenient mode's kept check, written by the author where the reader sees it.

## 5. Tests

**A `*.test.yo` file is run, not proved:** its `test(...)` bodies and its functions. Its `law`, `lemma` and `logic` definitions are proved wherever they are written, because nothing runs them (VERDICTS-110 D14 items 2a and 2b).

- A test's `assert(f(2) == 4)` would be an obligation, and it is provable only when `f`'s contract already says what the test checks. The test exists because it does not.
- Test helpers are full of `unwrap()` on values the test just built. Proving them costs annotations and finds nothing a failing test would not.
- `yo test` already compiles with `--no-verify`.
- `main`, the docs' examples and the CLI cases are ordinary code and are proved.

So the end state has two things that are not proved: an unsafe function and a test file.

## 6. The timeout rule

*2026-12-29: items 1 to 5 are written for Z3. For Yo's own prover the rule is PROOF_KERNEL K-D11 and §11.7: the budget is a count of the passes' and the kernel's steps, there is no retry clock, no backstop and no solver to install. What stays is item 1's rule, item 4's measure (a proof that used more than a quarter of its steps is `brittle`), and the cost named at the end.*

1. **A give-up at the budget is `unproven`, and `unproven` fails.** The budget is Z3's `rlimit`, so the verdict is a function of the query, the pinned solver and the budget, on every machine. It is cached like any verdict.
2. **The automatic 20× retry goes at S7.** It is where the wall clock comes into reach: the one retried query that used 90.3 M units ran 87 and 112 s against the 120 s backstop, and it is the open `issues/2026-10-25-spec-insertion-sort-flips-to-unproven-under-machine-load.md`. At 5 M units the worst measured query is 7.6 s, 16 times under the backstop. A per-function budget in the signature is not designed until std's proof sweep shows more than 1% of functions that cannot be decomposed.
3. **The backstop is never a verdict.** If it fires, the run fails as `solver-error`, says "rerun", caches nothing and counts nothing. PD5 requires that it does not fire.
4. **A proof that uses more than a quarter of the budget is `brittle`:** counted in every summary, ratcheted by RV-1. `z3_rlimit_used_of` (`src/verifier/z3.yo:884`) already reads the number; the JSON gains `rlimit_used`.
5. **A machine with no solver cannot build** at S7, with one line that names the install. The solver ships with `yo` (SD, G6).

**The cost this accepts.** The verifier's completeness becomes part of what a `yo` upgrade may break: a new pin or an encoding change can turn a proof into `unproven`. Under D2 it cost a kept check. PD5's `brittle` ratchet and a release gate that re-proves std, `src/` and the evals corpus cold under the new binary are the defence. An explicit check is the author's valve.

## 7. Cost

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

The measurements behind it (a generated 320-function module, the fixtures' solver tail,
std at today's coverage) are the verdict's "What was measured".

## 8. The gates for S7

| Gate | Holds when | Today |
| --- | --- | --- |
| **PD1** the subset is total over safe code | No function without `unsafe(...)` is `outside-subset` or `subset-error`, in std, `src/`, the docs' examples and the CLI cases. A construct the encoder cannot model gets a sound weak encoding (its result unconstrained), never a refusal | std 95.3% outside; `src/` sample 97.1% |
| **PD2** std is clean | Every std function is `ok` or unsafe, and RV-1 holds the count at 0; the unsafe functions number at most today's share (12.1%) and never more than the release before; the spec name list holds only waivers (S6d's T2); every `assumed()` is on an unsafe function | 5 non-vacuous `ok`; 429 unsafe; 9 `ensures` |
| **PD3** the compiler is clean | Every function of `src/` is `ok` or unsafe: SELF_VERIFICATION M4. M3 (the front end, `src/verifier/`, `src/types/`) is the rung before it and is confirmed as a gate | M0; 89 unsafe functions |
| **PD4** the cost is bounded | (a) warm, nothing changed: at most 1.10 times the solver-off `yo check`, on std and on `src/`; (b) one function edited: at most 2 s over solver-off; (c) cold: proving std costs at most what `check ./std` costs without it, in instructions, and no check takes more steps than one function's budget; (d) peak RSS at most 1.15 times that of the run without proving; (e) `src/` cold at 4 jobs in 45 minutes. *(c) to (e) restated 2026-12-29 for Yo's prover; the numbers are a judgment, set again from v0.3.1's first measurement* | (a) 1.12 to 1.16 at 320 functions, inside the run-to-run spread; (b) 0.2 s; (c) 52 to 62 ms outside the tail, one query at 112 s; (d) 1.01 to 1.11, all with Z3. With Yo's prover (2026-12-27): std 183 s without proving, 495 s more for its proofs; `src/` did not end in 5 h 22 min of CPU time |
| **PD5** verdicts are stable | G5; no backstop firing in ten runs of one commit, side by side, on machines of different speed; `brittle` at most 2% of std's proved queries, and the count never rises | 2 of 322 brittle (0.6%); 4 over budget; one query at 73% to 93% of the backstop |
| **PD6** agents can write it | TD-1's harness with the rule on, against the lenient default: within 5 points on every tier after three repairs; within 15 points on the first attempt, middle tier. The share of obligations closed by an explicit run-time check is reported, and under 30% | not run at every tier. A pilot on 18 small tasks that the prover reaches ran on 2026-12-31 ([`PROVED_ARM_PILOT`](../archive/PROVED_ARM_PILOT.md)): two cheap models, 180 of 180 in both arms, 170 against 176 at the first answer. No `panic`, but 7 answers have a branch that cannot be taken and would be wrong. It says nothing of code beyond the prover's reach |
| **PD7** an `ok` is true | G1b, over std's unsafe functions; RV-3a's share of std's `ok` functions with a surviving mutant under a number set at its first run; no vacuous `ok` among functions that owe a spec, by PROOF_KERNEL §11.2's probes `contradictory` and `trivial` | 81 of std's 86 `ok` are vacuous |
| **PD8** the prover is there | every release target proves one obligation in its smoke job (it read "the solver"; the prover is part of `yo` and reads one file of std) | not wired |
| **PD9** the token is the boundary | UW has landed; the functions `yo unsafe-report --json` lists are exactly the functions the verifier skipped, compared in CI; no `unsafe(...)` wraps nothing | a bare `p.*` compiles and is not reported |

**The size of PD1.** The census shares are sizes, not promised gains, since one signature can need several families. In order: strings (L1, v0.2.88 on the roadmap); `Option`, `Result`, enums, struct fields and `&mut self` writes; trees (L3); collections through contracts (L4) and R1; globals (L5); the mutable-place model for `RefCell` (L6); closures and `Dyn`; suspended bodies; floats as uninterpreted values; a pointer as an opaque word; iteration ([`VERIFIED_FOR_LOOPS`](VERIFIED_FOR_LOOPS.md): ranges, `&mut` walks, any `Iterator`, maps and sets, so that no `for` is outside the subset for being a `for`). L7 is what makes 6,475 loops tractable.

## 9. Stages

v0.3.0 is cut right after S6c. Stages are gated, and the releases are *Judgment*.

| Stage | Releases | Content | Exit |
| --- | --- | --- | --- |
| **UW** | before the freeze, as steps UA-A and UA-B of VERDICTS-112 (v0.2.93 to v0.2.95) | Every raw operation is inside `unsafe(...)`; an empty wrap is an error; `yo unsafe-report` lists functions; `Pragma.AllowUnsafe` is deleted. It changes what compiles, so it belongs in 0.3's surface | PD9's first two clauses |
| **A. Measure** | v0.3.1 to v0.3.2 | No behaviour change: reports gain `rlimit_used` and `brittle`; RV-1 counts functions that are not `ok` per package, and the count may not rise; an unsafe function is skipped by rule and listed. Beside it, as planned: std's D11a sweep, RV-2 | PD1's, PD5's and PD7's numbers are printed by every develop battery |
| **B. Subset** | from v0.3.1, complete for v0.3.6 | S5 by census share: strings, value enums and struct fields, L3, L4, R1; every `for` source ([`VERIFIED_FOR_LOOPS`](VERIFIED_FOR_LOOPS.md) VF-2 to VF-4). G1b | std at least 50% inside |
| **C. std clean** | v0.3.6, after K6 (it read "v0.4.x") | S6b when G1a, G1b and G2 hold. L5, L6, L7, closures, `Dyn`, suspended bodies. std's count reaches 0 and RV-1 holds it. `assumed()` off an unsafe function becomes an error. SELF_VERIFICATION M1 to M3. PD6's eval | PD2; M3 |
| **D. The compiler** | v0.3.7, after stage C (it read "v0.5.x on") | SELF_VERIFICATION M4, module by module, each held by RV-1 as it reaches 0 | PD3 |
| **E. S7** | v0.3.8, or the first release after PD1 to PD9 hold (it read "the first `x.y.0`", target about v0.6.0) | The lenient fallback is deleted: a check that is not proved fails the build. One PR, no seed gate, and no name deleted | — |

**When.** SELF_VERIFICATION estimates M1 at 4 to 6 weeks, M2 and M3 at a quarter each, and M4 at two to four quarters: 4.3 to 6.5 quarters from M1's start. If M1 starts in January 2027, S7 falls in 2028. *Judgment*, from cited estimates that predate every lever.

**Before S7** a package holds itself to the rule with RV-1's count at 0. There is no flag, no pragma and no package switch.

## 10. What would change this plan

- **No carrier.** M2's measured rate (functions proved per lane-week) putting M4's end past 2028. A name list in RV-1's file would then buy the flip earlier, at the price the maintainer ruled out.
- **The whole function is skipped.** RV-1 showing unsafe functions growing where no FFI or buffer work is being done. The fix is then a size cap or a per-function reason in `yo unsafe-report`, not a new exemption.
- **`addr_of` in the wrap list.** UW's sweep showing most of the 424 sites are arguments of calls that are already wrapped. Nothing changes then; if most are not, the list is right and the sweep is larger.
- **The explicit check as the valve.** PD6 reporting over 30% of obligations closed by `if`/`panic`. The default would then prove little more than the lenient one did, and the hard cases need better lemmas, not more checks.
- **Tests not proved.** A class of bug that only a proved test helper would have caught.
- **Overflow outside `ok`.** RV-2 or a field report showing overflow panics as a leading failure class in proved code.
- **No retry and no per-function budget.** More than 1% of std's functions needing over 5 M units after decomposition.
- **The walk-skip.** PD4a holding without it at 7,702 functions.
- **The cold cost.** `src/` cold at 4 jobs passing 45 minutes.
