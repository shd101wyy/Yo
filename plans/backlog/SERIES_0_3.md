# The 0.3.x series: the items of each release and theme after v0.3.0

**Status: PLAN, moved out of [`ROADMAP`](../ROADMAP.md) on 2026-12-25 so that the roadmap stays one line per item.**
The roadmap names the releases and the themes in order. This file lists what each holds, what it waits for, and
what its release notes may say. The reasons for the order, the maintainer's instructions and the open questions
Q1 to Q9 are in [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md). Each item's design is in the doc
it links.

**The order changed on 2026-12-29.** The maintainer: "lets make the proof related work the highest priority, then the
compilation performance, after that the correctness and other aspects". §1 has the rule, and §2 to §4 are regrouped
by it. The rank is the maintainer's; which item is in which release is the coordinator's, and may be overturned.
VERDICTS-128 had built the three firm releases on the checks of its audit and run the kernel track beside them.

"Pending Q*n*" marks an item planned as the verification audit recommends, which waits for the maintainer's
answer to that question of VERDICTS-128.

## 1. Rules

- **A row is a target.** What is gated is the sentence the release's notes may say. A release cut without it
  leaves the rest of its theme to the next row.
- **No release is v0.4.x.** The patch number counts up, as 0.2's did. An item is in a release, in a theme, on
  the filler list, on the unscheduled list (§8), or closed.
- **The order is by three ranks** (maintainer, 2026-12-29; `SERIES_0_3.order`): **proofs**, then **the compiler's own
  speed**, then **correctness and everything else**. When lanes or build slots are short, a higher rank is staffed
  first. Inside a rank a started item goes before a new one. Inside the third, correctness goes first, then what lets
  a model write correct Yo in fewer rounds, then reach.
- **What a proof stands on is proof work, whatever it is called.** A proof that a compiler fault makes false is worse
  than no proof, because its check is erased. So these are in the first rank: an S1 that lets safe code break what the
  obligations assume (a `&mut` that is not exclusive, a value read after its move or its end), a false "proved", and
  the nets that look for one (`yo test --props`, PROOF_KERNEL §11.6).
- **A regression is fixed before the release that would carry it**, in any rank.
- **Changing the surface**: the rule is VERDICTS-128, "The rule for a breaking change inside 0.3.x". It is decided
  again when the first package or C consumer from outside exists (the triggers of
  [`PACKAGE_SOURCES_AND_MIRRORS`](PACKAGE_SOURCES_AND_MIRRORS.md) stage 3 and of [`STABLE_C_ABI`](STABLE_C_ABI.md)).
- **Measure before optimizing.** No performance item starts before v0.3.1's re-baseline, and each PR states its
  measured before and after.
- **A pair that waits for a seed is staggered**: Generation A lands one release before Generation B, and the lane takes
  its next item meanwhile.
- **What a release may say of a program.** Until PROOF_KERNEL step KR: it is consistent with its stated contracts
  on every input that was tried, and it stops where it is not. From KR: a check the build reports as proved holds
  for every input, on every call that returns; the others are as before. After K6: a clause that cannot run is
  proved too, or the build fails. A loop that never advances, a stub that panics and an addition that traps
  satisfy every contract, so "terminates" and "does not trap" are said only where a test budget or a proof says
  them. "Correct" needs a person who read the spec page (Q1).
- **What stays with a person**, and no release claims: that the spec says what was asked, that it is complete, and
  that a waiver is honest.

## 2. v0.3.1: proving is cheap enough for every build

**Proofs.**

- **The cost.** A budget of steps for each function, then a cache of results
  ([`PROOF_KERNEL`](PROOF_KERNEL.md) §11.2): `yo check ./src --report` ends, and a second run proves only what
  changed. Then the summary line is in every `yo check`, `yo compile` and `yo build` without `--report`.
  The key of a result holds the hash of every body the obligation read (a small callee's too), the target, and the
  prover's version with its limits. A hit is charged the work it saved, so a warm build proves what a cold one does
  (PROOF_KERNEL §11.7).
- **What the later passes rest on is measured first**, before any of them is built (PROOF_KERNEL §11.8): how much Lean's own
  automation closes of what is open, and how fast Yo's kernel evaluates a bit-vector certificate. The pilot of PD6, whether a
  model can write what the prover accepts, ran on 2026-12-31 ([`PROVED_ARM_PILOT`](../archive/PROVED_ARM_PILOT.md)): it can, where the prover
  reaches the code. So the reach is what counts.
- **A wrong contract is named**: the report says `contradictory` and `trivial`, and an `assert` is a check that can go
  (PROOF_KERNEL §11.2).
- **The report says what it leaves out**: the summary counts the functions that were not looked at, and `--explain` names a `panic` that the body
  reaches (PROOF_KERNEL §11.2, issue #3021). Before the summary is printed without `--report`.
- **KE** (`--proved-checks erase`) if it missed v0.2.100, and **KE2**: a direct call whose `requires` are proved skips
  the entry check.
- **`yo test --props`**: inputs generated by type for every contracted function and every law, a small exhaustive scope
  and then random from a printed seed, under the sanitizer and a step budget. A failure is shrunk and appended to a
  regression file as a Yo test. A function with no contract is run for traps (step 3; AGENT_ONLY_POSITION RV-2). It
  moved here from v0.3.2, because erasing by default waits for it: it looks for a proved check that fails.
- **What a program says reaches the prover.** On 2026-12-28 2,614 of std's 4,591 checks were proved, and only 48 of the
  other 1,947 stopped at a limit of the search. So the rules that turn a body into obligations (KY,
  `src/verifier/yir/gen.yo`) come before new search passes. By the first cause of each row, an approximate split:
  - a loop forgets everything it assigns (525): the bounds of a counter, and what the loop leaves alone;
  - a write through a raw pointer (266, of which 166 are the `requires` of a call): the callee's contract stands in
    for its body, which KE needs too;
  - a call through a function value, often the allocator (208): what such a call can change. A raw pointer may name
    anything that was ever lent, so the prover takes such a call for a write to all of it, and trusts no rule that
    `unsafe` code would have to keep (decided 2026-12-29). LLVM's `noalias` will need one
    ([`LLVM_BACKEND`](LLVM_BACKEND.md) LB-D8), and decides it then;
  - an operation with no rule (158): the operator table;
  - arithmetic about which the source says nothing (373): a `requires` in std, or a fact that every value of a type
    keeps. No pass can find it.
- [`VERIFIED_FOR_LOOPS`](VERIFIED_FOR_LOOPS.md) VF-1: a `for` over a range or `xs.indices()`.
- Every S1 that a proof stands on (§1) is closed.

**The compiler's speed.**

- The re-baseline ([`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) P0) and what is left of
  [`EVALUATOR_PERFORMANCE`](EVALUATOR_PERFORMANCE.md) §6's v0.2.92 and v0.2.93 rows.
- What is left of [`COMPILE_TIME`](COMPILE_TIME.md) A1 to A4: the stored std on every host, a build with nothing to do
  under 1 s, lld from the bundle.
- The two censuses that §3 waits for (EP11 (b), EP12).

**Correctness.**

- The other S1s open at v0.3.0, and each one the re-probe finds.
- The open column of [`OWNERSHIP_BORROWING_ORIGINS_AUDIT`](OWNERSHIP_BORROWING_ORIGINS_AUDIT.md) §3 is emptied (15
  docs on 2026-12-16), and the audit is archived.
- [`TYPE_SYSTEM_SOUNDNESS`](TYPE_SYSTEM_SOUNDNESS.md)'s tail: ArrayLen, Phase 6 step 4, trial fidelity. If the
  release is too full, this moves to v0.3.2.
- std's generic bodies are checked uninstantiated
  ([question](../../issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md)), as a
  step on the loan-facts pass: the generic body checked once, open.
- A nightly job compiles generated safe programs under the sanitizers, two C compilers and two optimization levels,
  and files what it finds (step 5 of VERDICTS-128). It runs from here on.
- [`VERDICTS-132`](../verdicts/VERDICTS-132-literal-component-reference.md) step 2: such a component or argument is
  the reference.
- `yo audit` and a committed `assumptions.tsv` (step 1; it takes in
  [`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md) RV-1's counts). The file lists each `assumed()` clause, function
  that holds `unsafe(...)`, `extern` and `c_include` declaration, spec-baseline line, clause that cannot run and
  exported function with no contract, the hash of each exported contract, and the test names. `yo build` fails when
  the file and the tree differ.
- `yo doc` gains a contract section for each function: Requires, Ensures and Decreases, one clause per line in its
  Yo text, each with the manifest's status word. A function with no contract says so (CR-1 of RV-5).
- std's written specs start, as VERDICTS-129 rules, on its exported API in order of use (the scope is pending Q4),
  with the run-time cost of the asserts measured on the first hot module.

**The rest.**

- *Language:* `x.narrow(T)` and `x.truncate(T)` ([`LANGUAGE_FEATURE_CANDIDATES`](LANGUAGE_FEATURE_CANDIDATES.md)
  N9); [`ASYNC_GENERATORS`](ASYNC_GENERATORS.md) AG-1 behind its abort, benchmark and eval gates; the handler
  literal ([`LEXICAL_HANDLERS`](LEXICAL_HANDLERS.md) LH-3) only if its eval LH-E shows a gain; the surface ratchet,
  its baseline taken at v0.3.0 ([`AUSTRAL_ADOPTION_CANDIDATES`](AUSTRAL_ADOPTION_CANDIDATES.md) AU16).
- *std:* [`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md) P3 (owned number formatting and parsing; its two S2s are closed, and it is the first half of [`FREESTANDING`](FREESTANDING.md) F2).
- *Run time:* MT, `main` runs on the process's main thread with 64 MiB, a root asks for more with `main_stack_size`, and an exhausted stack
  says so ([`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md) §A2).
- *Build:* NA, the builtins for C sources and frameworks, `build.target`, and link options of `yo test` (VERDICTS-142 §A1).

**Waits for** v0.2.98 and v0.2.99, which print from YIR, for KE; `yo test --timeout` (SK10, in v0.2.93) as the step
budget of `--props`, and `Type.build` (in v0.2.89).

**Its notes may say** "every build says which of its checks are proved", when the line needs no flag and adds at most
10% to the time of a second build of std and of markdown-yo. The 10% is a judgment, to be set again from the first
measurement. And "nothing a package assumes changes silently", when 12 of 12 scripted evasion edits fail `yo build` with
the line named, and 0 of 10 refactors change the file.

**Claim (S)**, "safe code that the checker accepts has no memory-safety hole"
([`VALUES_AND_OWNERSHIP`](../reference/VALUES_AND_OWNERSHIP.md) §10), belongs to no release. The first one may make it
that has no open S1 at its tag and whose candidate passes `scripts/test7.sh`. Whether it also waits for clean runs of
the pass is
[open](../../issues/questions/2026-12-22-may-v0-3-1-claim-soundness-before-the-second-opinion-has-run-clean.md);
the audit recommends that it does. The question was written when the pass was to be a second opinion. What the claim
can wait for is that the generated-program job and the probing lanes find no hole in the pass.

## 3. v0.3.2: a proved check is not in the program

**Proofs.**

- **S6b, erase by default** outside `yo test` (PROOF_KERNEL §11.2). Its gates: G1a and G2, KE in two releases, and
  `yo test --props` run against kept twins with no proved check failing. std's sweep is not among them (DEFAULT_ON_VERIFICATION
  §4, G1b, 2026-12-29). If KE ships in v0.3.1 instead of v0.2.100,
  S6b is v0.3.3's.
- **K4 starts**: `Seq`, `Set`, `Multiset` and functions in the Lean encoder, and the translation of clauses that cannot
  run cut out of `vc.yo` (`spec-terms.yo`, PROOF_KERNEL §11.3). std has three such clauses and `src/` one, so it adds
  reach for user programs and nearly nothing to std's count.
- **K5, the passes without a quantifier**, in PROOF_KERNEL §11.8's order as v0.3.1's measurements leave it: products and quotients, shifts and bit
  operations, small helper functions, and a clause that calls a function with a contract. The design doc of `assert_by` and `calc`.

**The compiler's speed.**

- **An edit costs what it changes** (COMPILE_TIME A5): `yo-out` keeps the session, and an edit of a project evaluates
  the changed module and what depends on it again. The target is 5 s for one line of markdown-yo, 232 s in v0.2.94.
- std's bodies are checked on demand (EVALUATOR_PERFORMANCE EP12, D4), and a bounds-checked generic body is not
  evaluated again for each instantiation (EP11 (b), D3), each behind its census. A census under half ends EP11 (b).

**Correctness.**

- In a test build, and only there, every clause runs: `==>`, a quantifier bounded by its clause, a `logic` call and
  the ghost collections execute, and a `law` becomes a property (step 2; pending Q3). `--props` then covers them.

**The rest.**

- *Fewer rounds:*
  - a spelling a model writes by reflex from another language gets a coded diagnostic with a unique repair
    (AGENT_ONLY_POSITION TD-2); repair tiers (FL-4); `yo gate` (FL-5);
  - E0601 says which type is the declared one ([`ROC_ADOPTION_CANDIDATES`](ROC_ADOPTION_CANDIDATES.md) RO17); a
    failed compile-time check is reported at the caller's line (RO14,
    [`SILK_ADOPTION_CANDIDATES`](SILK_ADOPTION_CANDIDATES.md) SK14);
  - warnings with a unique repair for an unused import (SK13,
    [`UNISON_ADOPTION_CANDIDATES`](UNISON_ADOPTION_CANDIDATES.md) UN18) and for a `&mut` parameter that is only read
    (SK3);
  - `todo()` reports the expected type and the values that fit (LANGUAGE_FEATURE_CANDIDATES N4, and Rust L4 in its
    §9); `expect_panic` (N8); `dbg(&x)` (RO22); `yo test` compiles the blocks of doc comments (UN26); `main` may
    return a `Result` (SK5);
  - a borrowed `for` over an array (N16), tuples of five or more (N5), a computed generic value in a user type
    constructor (N6).
- *Language:* ASYNC_GENERATORS AG-2 and AG-3.
- *Build:* NB, `build.c_library` and `build.framework` ([`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md) §A1).
- *std:* CE-1, `TaskScope`, `map_concurrent` and `retry` ([`COMPOSABLE_EFFECTS`](COMPOSABLE_EFFECTS.md) §3.10). NO_LIBC_BY_DEFAULT P7 (Yo's own DNS resolver) left this release on 2027-01-01. Its two S2s are fixed by the helper thread, and it comes with LN2 if a program needs it (VERDICTS-141).

**Waits for** KE and `--props` as above; for *Fewer rounds*, TD-1's ranking and the evals corpus (AGENT_ONLY_POSITION
§10, B4; `scripts/eval/surface` is its start).

**Its notes may say** "a proved check of your package is not in the program", when S6b's gates hold (std's own checks stay:
[who proves them](../../issues/questions/2026-12-29-who-proves-the-checks-of-std-in-a-users-program.md) is open); and "every clause that can run is
run, on inputs its author did not choose", when, of three seeded wrong bodies for each contracted function of
`tests/spec/fixtures/valid` and `std/collections`, at least 80% are found within 10 CPU-seconds per function, and at
most 10% of the clauses K0 counts `unchecked` stay so. *Fewer rounds* has no sentence of its own until a model run is
approved.

## 4. v0.3.3: facts about every element

**Proofs.**

- **K4 ends**: `logic`, `lemma` and quantifiers; every `tests/spec` fixture has its Lean proposition, and
  `yo check --lean-export` writes it.
- **K5, the quantified facts**: every element of a list, sorted, a `for` over a list with its `invariant`, two lists
  that do not overlap, `Seq`, `Set` and `Multiset`, a `lemma` by induction, and a proved `decreases`. In
  [`VERIFICATION_COVERAGE`](../reference/VERIFICATION_COVERAGE.md) these are the rows whose plan is `K5` or `K6`.
- **An author's way out** of a true clause the search does not prove: `assert_by` and `calc` (PROOF_KERNEL §11.2). K6 needs it.
- **The parity count** (the share of Z3's record that Yo's kernel proves) is published with each release from here on,
  and may only rise.

**The compiler's speed.**

- Forked `check <dir>` (EP16; PARALLEL_COMPILATION P4 step 2); the LSP revalidates per definition (EP17); the
  self-build compiles its C in chunks (P2). Its target is COMPILE_TIME §8's.
- Interned type ids, symbols and the compiler's own hasher start here and go on, with no surface change (EP9 steps B
  and C, EP10, EP8, EP4 step 2).
- Memory: the holder census (EP18), then the levers it ranks in
  [`EVALUATOR_MEMORY_REDUCTION`](EVALUATOR_MEMORY_REDUCTION.md) §8.3 and
  [`CODEGEN_MEMORY_REDUCTION`](CODEGEN_MEMORY_REDUCTION.md); `yo check --costs` (SK11).

**Correctness.**

- `yo test --strength`: for each contracted function the degenerate bodies its result type admits (the default
  value, an argument, `.None`, an early `.Err`), then mutants of its body, each run on `--props`' inputs. Each is
  killed by the contract, killed by a test only, or survived; `restated` and clause coverage stand beside the rate.
  An exported function whose contract a degenerate body satisfies is `weak`. The number goes in the manifest and may
  not fall (step 4; it may finish in v0.3.4).
- The spec page, `yo context --spec <package>`: the exported surface with its contracts and laws, the thing a person
  reads, from the renderer `yo doc` uses (RV-5; whether anyone reads it is Q1). Under a clause with a quantifier or
  `==>` it shows the clause's structure in fixed words with every atom left in Yo (CR-2). Under a contract it shows
  the degenerate bodies that also satisfy it and a result it refuses, from this release's runs (CR-3).
- std's exported contracts are re-admitted by this number: a `weak` one is strengthened or removed (pending Q4).

**Waits for** v0.3.2's half of K4; for the compiler's speed, v0.3.1's baseline.

**Its notes may say** "a weak contract on an exported function is named", when at least 36 of 40 contracts labelled
before the tool exists (10 each strong, weak, vacuous and restated) are classified as labelled. For the compiler's
speed: the latency table of RO16, v0.3.0 against v0.3.3, and the instruction, allocation and memory ratchets only fall.

## 5. v0.3.4 to v0.3.8: the proofs, to proved by default

The maintainer asked on 2026-12-29 for K6, S6d and S7 to be planned in the 0.3.x series (`SERIES_0_3.k6-s6d-s7`). They
had no release before. The steps and gates are [`PROOF_KERNEL`](PROOF_KERNEL.md) §11.2's. Which release is which is the
coordinator's, and may be overturned.

| Release | Step | It needs |
| --- | --- | --- |
| v0.3.4 | **K6**, and K3 | K4, the quantified facts of K5 and an author's way out (v0.3.3) |
| v0.3.5 | **S6d** | K6; std's exported contracts re-admitted by strength (v0.3.3); the eval |
| v0.3.6 | PROVED_BY_DEFAULT stages B and C: std is clean | K6; S6b (v0.3.2); L6's frames for the bodies that suspend; the overflow question answered |
| v0.3.7 | Stage D: `src/` is clean | stage C |
| v0.3.8 | **S7** | PD1 to PD9 |

- **"Clean" is about what a program does, not about how much is written down.** A function is `ok` when every index, division,
  shift and `requires` at a call in it is proved, and each clause it has (PROVED_BY_DEFAULT P8). It may have no clause. The sweep
  that writes contracts for `src/` stays outside the series (§8), so v0.3.7 says that the compiler does not index out of bounds,
  and not that it compiles correctly.
- **What stands beside the sentence** in the notes of v0.3.6 to v0.3.8 (2026-12-31, issue #3021): how many functions of std, or of `src/`, hold
  `unsafe(...)`, how many contracts are `assumed()`, how many functions were not looked at, and that a proof is about one call in one thread.
- **The order is fixed and the numbers are targets.** Unlike §2 to §4, a row here is not cut without its item: a flip that
  fails builds cannot be half done. A release that is needed earlier takes the next number and the rows move down by one.
- **Work of a later row starts before its release.** Stages B and C need no flip, so their constructs land from v0.3.1 on,
  one by one, by the number of checks each unlocks; the count of functions that are not proved may only fall.
- **The estimate is weak.** [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md) §9 puts S7 in 2028, from figures older than Yo's own
  prover. At v0.3.3 it is made again from the parity count, the share of std's checks that are proved (2,614 of 4,561 at
  v0.2.96), and what a month of K5 added.
- **What only the maintainer can give:** the eval of S6d (condition T3) calls models, about 100 USD (Q8). Without it S6d
  waits, or T3 is dropped by their decision; K6 and stages B to D do not wait for it. PD6 of S7 is an eval too.

A function the kernel path calls proved keeps its asserts under `yo test`, for good: a proof and a run that disagree are
the detector of a wrong obligation that needs no solver.

1. **K6, parity (v0.3.4)**: every row of Z3's record is proved, on one commit. Then a clause that
   cannot run is proved or the build fails, `unchecked` ends, and Z3 leaves CI on the two conditions of PROOF_KERNEL §11.6.
   With it, the degenerate-body check is
   repeated with the prover; trap-freedom, overflow included, becomes an obligation for exported functions
   ([question](../../issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md)); a
   counter-example, when a pass proposes one and a run confirms it, is printed as a Yo test (PROOF_KERNEL §11.2).
2. **K3 (v0.3.4)**, Mathlib checked nightly. It waits for K4 and not for K6, and starts when a proof wants a lemma from it
   (pending Q6). With it a `lemma` may cite a Lean theorem (PROOF_KERNEL §8, question 3).
3. **Written specs by default (v0.3.5)** ([`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md) S6d, added by VERDICTS-129:
   K6, std's baseline at 15% waivers or under, and the eval; how the audit changes T2 and T3 is in VERDICTS-128,
   pending Q4 and Q9).
4. **More of the language can be proved (from v0.3.1, complete for v0.3.6)**: [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md) stages A to C,
   VERIFIED_FOR_LOOPS VF-2 to VF-4, contracts for closures (LANGUAGE_FEATURE_CANDIDATES N1, as a design doc first),
   and bodies that suspend ([`LOWERED_IR`](LOWERED_IR.md) L6).
5. [`SELF_VERIFICATION`](SELF_VERIFICATION.md)'s ladder, suspended until std's exported API is done; then the way to v0.3.7.
6. **Proved by default (v0.3.8)** (PROVED_BY_DEFAULT S7: PD1 to PD9).

[`SAFE_MODE`](SAFE_MODE.md)'s two open pieces go with this rank: guards inside an imported module
([`SAFE_MODE_5B`](SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md) Phase 3), std's first, after KE and the cache of results and not with KE
([question](../../issues/questions/2026-12-29-who-proves-the-checks-of-std-in-a-users-program.md)); and strict mode (Phase 6) with S7
in v0.3.8.

[`PROVEN_CORE`](PROVEN_CORE.md)'s rungs are a track of their own with no release. Its Core is the fragment of YIR with
a Lean specification ([`LOWERED_IR`](LOWERED_IR.md)), so its P1 builds no printer; its P3 checks K4's propositions.

**The eval is not scheduled** (step 6). It measures escaped bugs, programs that pass the gate and are wrong, per arm:
the pack alone, contracts written with the body, contracts written first by another session, and that with the
reports of steps 3 and 4 fed back. It calls models (about 100 USD) and is not approved (Q8). Three things wait for
it: condition T3 of S6d, a kill-rate floor for `weak` above "a degenerate body satisfies it", and whether the pack
teaches writing the spec first in a second session. Its seeded half needs no model and is the acceptance test of
steps 3 and 4 above.

## 6. The themes after v0.3.3, in order

A theme takes the releases its gate needs. None has a number or a date, and the order may change when a firm row
ends. The proofs of §5 go before all of them, and so does what is left of the compiler's speed (§4's second list, and
[`COMPILE_TIME`](COMPILE_TIME.md) B6).

1. **Rust-parity borrows**, each item as steps on the loan-facts pass:
   [`BORROW_CHECKER_COMPLETENESS`](BORROW_CHECKER_COMPLETENESS.md) P6 (scoped threads), P7 (lending iterators), the
   rest of P2 and P4, P5 (`Rc(&T)`) with the container walls of
   [`REFERENCES_AND_ORIGINS`](REFERENCES_AND_ORIGINS.md) (N2c to N2e), P1b-2, which is designed on it, and Origin
   projection (#2404). *Gate:* `tests/origins/rust/DIVERGENCES.tsv` has no row "rejected pending a parity item"; the
   positioning line then says parity.
2. **One lowering, what is left of it.** LOWERED_IR L8: the mutation summaries, the generator's liveness and the move
   checker's E0901 and E0907 read YIR, and their walks of the tree are deleted. *Gate:* each analysis gives the same
   verdicts on its corpus before and after. If the campaign stopped at one of its stop points (LOWERED_IR §14.11),
   the stages it did not reach return here.
3. **The agent loop.** A resident checker behind the one-shot commands (AGENT_ONLY_POSITION FL-1;
   EVALUATOR_PERFORMANCE EP13) with a replay differential in CI (SK12); `yo diff <rev>`, which classes a change as
   contract, body or both (FL-3); the ambient report and totality in `yo context` (SG-1, SG-3, SG-4;
   [`EFFECT_TS_ADOPTION_CANDIDATES`](EFFECT_TS_ADOPTION_CANDIDATES.md) FX6 step 2), then a capability column in the
   manifest; `yo rename` and `yo context --dependents` (UN12, UN15); test selection by import closure (UN8 (a) and
   (b)); a seeded order for the ready queue under `yo test`; pinned checks (DC-2); DM-2 to DM-5. *Gate:* each item's
   own measure in AGENT_ONLY_POSITION §3. FL-2, RV-3b and TD-3 follow it on their thresholds.
4. **Executors.** [`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) EX-1, EX-2 (`io.spawn_send`), EX-3
   (`std/async/executor`, the simulation executor `std/io/sim`, a blocking `Io`), then the root `global_io` and the
   strict check that a task waits only on its own executor (§16); a blocking await that nothing can complete panics
   ([question](../../issues/questions/2026-12-17-should-a-blocking-await-that-nothing-can-complete-stop-with-a-panic.md)).
   What the simulated `Io` takes in is USER_DEFINED_IO_EXECUTORS §11.1. *Gate:* EX-3's two in-tree executors.
5. **Fast programs.** [`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md) CP0 (the counters), then CP2f (a range pass over
   the overflow and index guards, the measured integer-loop gap to Rust; it is a pass over YIR's `check` statements,
   so it follows v0.2.98); the cost of the run-time asserts that no proof erases, from
   v0.3.1's measurement on std. *Gate:* CP0's numbers,
   published before and after. Then `std/simd`, from the first kernel of std that it makes faster than clang's own vectors
   ([`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md) §B3).
6. **The floor.** Since 2027-01-01 ([`VERDICTS-141`](../verdicts/VERDICTS-141-no-libc-is-a-target-not-the-default.md))
   no libc is not the default on Linux, and there is no `--libc` flag and no flip (NO_LIBC_BY_DEFAULT P9 is void).
   The theme is [`FREESTANDING`](FREESTANDING.md) §8, one table for both plans: M1 (static musl gets Yo's own
   `mem*`), F1 to F4, W4b, then LN1 (`x86_64-unknown-linux-none` and `aarch64-unknown-linux-none`);
   [`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) A5 (a threaded heap of Yo's own) is decided, go or no-go, on
   its own measurement, or when LN3 needs a threaded heap where there is no libc. *Gate:* each phase's own in that
   table.
7. **Packages.** The package boundary and the orphan rule decided
   ([question](../../issues/questions/2026-12-16-should-yo-have-a-package-boundary-and-an-orphan-rule.md);
   LANGUAGE_FEATURE_CANDIDATES N2); a dependency is sealed unless its consumer lists more, the capability allow list
   per package (ROC_ADOPTION_CANDIDATES RO1, on AGENT_ONLY_POSITION SG-2); the C flags that a dependency may set are a
   list (VERDICTS-142 §A1); PACKAGE_SOURCES_AND_MIRRORS stage 2
   (tarball sources, a mirror chain, `yo cache export` and `yo cache verify`); the manifest's `yo` version is
   enforced ([question](../../issues/questions/manifest-package-yo-msrv-field-is-parsed-but-never-enforced.md)).
   *Gate:* all four before a package from outside exists.

## 7. Small work and waiting verdicts

**Breaking changes waiting for a verdict**, each of which then lands under the rule of §1:

- `T(x)` traps on a value that does not fit
  ([question](../../issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md));
- `Shl(Self)` and `Shr(Self)` leave the integers
  ([question](../../issues/questions/2026-12-05-should-the-integers-keep-shl-self-and-shr-self.md));
- a `-> &T` call result is read with `.*`
  ([question](../../issues/questions/2026-12-12-a-call-result-reads-its-referent-without-a-deref.md));
- an argument for a defaulted parameter is passed by label
  ([question](../../issues/questions/2026-12-07-should-an-argument-for-a-defaulted-parameter-be-passed-by-label-only.md));
- `assumed()` is legal only on a function that holds `unsafe(...)` (Q7; today it is legal on any function);
- the renames of [`MODULE_PREFIX_STUTTER_REMAINDER`](MODULE_PREFIX_STUTTER_REMAINDER.md).

**Filler, in any release** (std or tools only):

- HTTP server keep-alive ([`ASYNC_DEADLINE_COMBINATOR`](ASYNC_DEADLINE_COMBINATOR.md));
- [`RAW_AND_FENCED_STRING_LITERALS`](RAW_AND_FENCED_STRING_LITERALS.md);
- JSON helpers over the shape forms ([`EXTENSIBLE_DERIVE`](EXTENSIBLE_DERIVE.md) RF-J);
- `display_width`, then `graphemes`; `inflate` and `gunzip` ([`VERDICTS-142`](../verdicts/VERDICTS-142-native-sources-the-main-thread-and-std-gaps.md) §B1, §B2);
- `Instant.now_on(io)`, the clock read beside a timer ([`USER_DEFINED_IO_EXECUTORS`](USER_DEFINED_IO_EXECUTORS.md) §11.1);
- `Wrapping(T)` and `Saturating(T)` (LANGUAGE_FEATURE_CANDIDATES N15), and the rows marked "std filler" in its §9;
- typed HTTP and TLS errors
  ([question](../../issues/questions/2026-12-09-should-std-type-the-http-and-tls-errors.md));
- `Reader.try_read`, so that a buffered line reader can report a failed read
  ([`ASYNC_LINES_NEEDS_A_NONTHROWING_READ`](../archive/ASYNC_LINES_NEEDS_A_NONTHROWING_READ.md));
- what is left of [`STD_RUST_ALIGNMENT`](STD_RUST_ALIGNMENT.md), whose last planned PR, P-5, landed in v0.2.93;
- the one-time rename of the issue docs filed before 2026-10-14 to dated names
  ([`issues/README.md`](../../issues/README.md));
- the follow-ups of the [`SEED_VERSION_AUTOMATION`](SEED_VERSION_AUTOMATION.md) ledger.

## 8. Not in 0.3.x, or not scheduled

| Item | Why |
| --- | --- |
| A sentence that calls a program "correct" when no person has read its spec; proofs about interleavings; C validated against the source for each compilation (PROVEN_CORE P4) | The audit: intent enters only through a person's words; the other two are out of reach for this series. What a logic for shared memory would start from is in [`FORMAL_VERIFICATION`](FORMAL_VERIFICATION.md), "What threads share" |
| The contract sweep of `src/` (6,451 functions), and of std's private helpers (pending Q4) | The audit: a compiler's correctness is not a set of per-function postconditions, each clause is a run-time cost in every build, and the generated-program job covers the same risk; their baseline lines stay as recorded debt |
| A gate on the presence of a spec in place of its strength; a second model's review as a gate; contract mutants judged by a prover before K6 (AGENT_ONLY_POSITION RV-3a) | The audit: presence is what a model satisfies first; a reviewer model shares the writer's blind spots; no build proves enough before K6 |
| A public mirror, a static index and `yo publish` (PACKAGE_SOURCES_AND_MIRRORS stages 3 and 4) | Their triggers: about twenty, then about fifty, packages by other people |
| Homebrew, Scoop, deb, rpm and nix channels ([`PACKAGE_MANAGER_DISTRIBUTION`](PACKAGE_MANAGER_DISTRIBUTION.md)) | Each waits for a first request; `install.sh` and `yo version` serve until then |
| [`STABLE_C_ABI`](STABLE_C_ABI.md) | Waits for the first Yo library shipped to another language |
| [`GITHUB_LINGUIST_SUPPORT`](GITHUB_LINGUIST_SUPPORT.md) | Linguist's popularity bar is not met |
| [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) | Its emitter (W3) is superseded: WebAssembly without Emscripten goes through LLVM ([`LLVM_BACKEND`](LLVM_BACKEND.md) §3.10). Its W2, the lowered form, is LOWERED_IR, in v0.2.95 to v0.2.99. W0 and W4 are scheduled in its §9, and W1 is void (VERDICTS-140, 2027-01-01) |
| [`COALESCING_OPERATOR`](COALESCING_OPERATOR.md) (`a ?? b`) | Paused by the maintainer on 2026-12-24 |
| [`SICP_IN_YO`](../archive/SICP_IN_YO.md) | A writing project, not language work; archived, its open std gaps are in LANGUAGE_FEATURE_CANDIDATES §9 |
| [`RF2_USER_DERIVE`](RF2_USER_DERIVE.md) | Parked by VERDICTS-99 until a real trait with many implementing types asks |
| COMPOSABLE_EFFECTS beyond the error channel and CE-1 | Undecided, and it must not weaken verification |
| Must-consume types (N3), `defer` and `errdefer`, error return traces, half-open ranges (N14), `Secret(T)` (N11), lock ranks (N12), a static stack bound (N10), a restricted `Io` (N7) | Open questions or investigations: each adds surface and none has its evidence yet. One that is adopted enters a release |
| [`COMPTIME_METAPROGRAMMING_AUDIT`](COMPTIME_METAPROGRAMMING_AUDIT.md) C1, C2, C4, C7 and C8 | No consumer; C3's premise went with the quote layer. The `Comptime` storage exclusion comes before C4 and is an [open S3](../../issues/2026-11-08-value-collections-that-own-heap-memory-derive-comptime.md) |
| A threaded evaluator (PARALLEL_COMPILATION P5), a migrating executor (USER_DEFINED_IO_EXECUTORS EX-4), files, sockets and threads on Linux without a C library (FREESTANDING LN2 and LN3) | Each waits for the measurement or the program its plan names. Freestanding targets left this row on 2027-01-01: they are planned in [`FREESTANDING`](FREESTANDING.md). Windows without the CRT (NO_LIBC_BY_DEFAULT P10) was dropped that day (VERDICTS-141) |
| The async runtime written in Yo ([`IO_INTERFACE_AND_STD_RUNTIME`](../reference/IO_INTERFACE_AND_STD_RUNTIME.md) §5) | One epoll backend as an experiment, after FREESTANDING LN2 (it was "after NO_LIBC_BY_DEFAULT P9"; P9 is void) |
| Async coroutines | Not planned ([`COROUTINES`](../reference/COROUTINES.md) Q7) |
| The candidate catalogues ([`plans/README.md`](../README.md)) and LANGUAGE_FEATURE_CANDIDATES §4 (rest and prefix patterns), §6 (`Soa`) and §9; the last section of [`FORMAL_VERIFICATION`](FORMAL_VERIFICATION.md) | Pull-only: an item enters a release when a release needs it |
