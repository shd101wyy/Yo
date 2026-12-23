# Yo Roadmap

**Updated 2026-12-23.** One line per item. The linked doc holds the detail,
the status and the history. A PR that lands, starts, slips or adds an item
updates its line here in the same PR.

## Positioning

Memory-safe without a collector or region lifetimes, checks its contracts at
run time and is building a proof kernel of its own, compiles to readable C11,
designed for the LLM era. Yo takes Rust's ownership
model (unique values, `Rc`/`Arc`/`Weak`, exclusivity-checked references whose
origins name *what* is borrowed) and adds explicit capabilities, comptime,
contracts on every function and a kernel that checks their proofs
([`backlog/PROOF_KERNEL.md`](backlog/PROOF_KERNEL.md): decided 2026-12-19, not built).

## Now: v0.2.93 to v0.3.0

Last published: v0.2.92 (2026-12-23), release notes:
<https://github.com/shd101wyy/Yo/releases/tag/v0.2.92>.

Approved by the maintainer 2026-12-01; the per-release lane table, the
sequencing and the risks are in
[`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md) §4. A row is a target,
not a gate.

| Release | Content |
| --- | --- |
| v0.2.93 | PROOF_KERNEL K2, a target and not a gate (the kernel for Lean 4's theory, `yo kernel check <export>`, which reads Lean exports and never Yo source (K-D7): every invalid proof of the Lean Kernel Arena's suite, pinned by hash, refused and every valid one accepted; the kernel and the gate script landed, one valid export of 466 is still not judged, and the CI and nightly jobs are open); [`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md) VF-1 as filler, not a gate (a `for` over a range or `xs.indices()` verifies with no invariant owed for its bounds, and its loop variable may be named in the leading `invariant(...)`; slips to v0.3.1 without moving the freeze); the `c_include` checker on, E0638 (VERDICTS-121); `yo test --timeout <s>` bounds each test's run, default 60 (landed; [`SILK_ADOPTION_CANDIDATES`](backlog/SILK_ADOPTION_CANDIDATES.md) SK10); moved from v0.2.92: [`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) UA-A ([`VERDICTS-112`](verdicts/VERDICTS-112-delete-allow-unsafe.md), Generation A: every raw operation and every call that passes a raw pointer inside `unsafe(...)`, an empty wrap an error, `yo unsafe-report` by function, RV-1's unsafe count per module; `Pragma.AllowUnsafe` accepted and ignored; the `unwrap`/`expect` ban replaced by a `requires`; `yo fix --unsafe-wraps` sweeps the tree); [`VERDICTS-122`](verdicts/VERDICTS-122.md) Q2: a receiver typed by a type parameter resolves a method at `Self = F` before the probe reads through `F`'s instantiation (the S1 `issues/2026-12-17-a-receiver-typed-by-a-type-parameter-is-probed-through-its-instantiation.md`), and `pp.*.clone()` with a non-`Clone` referent is E0610; [`STD_RUST_ALIGNMENT`](backlog/STD_RUST_ALIGNMENT.md) P-5 landed (the `Option`/`Result` callback slots are `f : Impl(FnOnce(...))` by value, and the 13 `Iterator` consumers take `f : F`; moved from v0.2.92); the borrow-checker audit's A0 ([`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) §5: P16 of [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md) corrected, and the nine programs where Yo and rustc differ recorded in `tests/origins/rust/DIVERGENCES.tsv` with their twins); its A1, from here to v0.3.0 (an open S1 in the look-ahead, the loop replay, a bounded walk or a name-keyed table is closed by a wall that fails closed, not by a new rule there) |
| v0.2.94 | PROVED_BY_DEFAULT UA-B (moved from v0.2.93: its seed must carry UA-A; Generation B: `Pragma.AllowUnsafe` deleted, its 565 lines removed by `yo fix`; `Io` and `Allocator` fields private behind `from_raw`; MEMORY_SAFETY, the docs, the pack, `yo explain` and the CLI cases); the 0.3 feature freeze (moved from v0.2.92 by VERDICTS-112): DEFAULT_ON_VERIFICATION S6c, the last item before v0.3.0, behind its eval (written specs are mandatory by default, for every function with a body, D11a; moved from v0.3.1 by D14; after PROOF_KERNEL K0 a spec is a contract checked at run time), with the spec sweep of the docs, the pack and the CLI cases before or with it (VERDICTS-104 measured 184 functions in `docs/en-US`, 11 in `pack/`, 296 in `tests/cli-cases`), and the asserts' run-time cost, split by kind on a hot std module at full spec density (PROOF_KERNEL §8 Q7, deferred from K0); beside the freeze and not part of it, PROOF_KERNEL KS (the spike: the fixtures' obligations as Lean propositions and one arithmetic pass, to measure early what the search can close) and then K3 (Lean core, then Mathlib, checked from Lean's export in a nightly job); either slips to v0.3.1 without moving the freeze; beside the freeze too, the borrow-checker audit's B0 ([`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) §5: the design doc of the loan-facts pass, which B1 to B3 build in v0.3.1) |
| v0.3.0 | Cut right after S6c (maintainer, 2026-12-11; ~early January 2027): whole-series notes and the rest of the docs pass, which carries AGENT_ONLY_POSITION §5's words (PHILOSOPHY and the README slogan "Auditable by people"). The soundness claim (S) only if the open S1s are closed, and that is not a gate. 0.3 says of verification what is true of it: a contract is checked at run time; the kernel is in the release if K2 holds, and "checks Mathlib" is said only if K3 does; proofs of Yo programs arrive with K4 to K6 (PROOF_KERNEL), in `yo check` and `yo build`; 0.3 has no command that proves (K-D7) |

**v0.3.0 carries the 0.3 surface** (what may change it afterwards is under "After v0.3.0"): values and origins, errors as values with
`try` and no `ctl`/`unwind`, `Io` as a value, a static `Impl(Future)` plus
`BoxFuture`, `gen`, `coro`, `global_allocator`, `logic`/`lemma` (proof-only
text until the kernel path checks it: PROOF_KERNEL K4), and
generics checked against their `where` bounds (`duck(T)` opts out). `for` stays beside `while` ([`VERDICTS-120`](verdicts/VERDICTS-120-keep-for.md)): an `invariant(...)` clause in the loop's head is its invariant in both ([`VERDICTS-123`](verdicts/VERDICTS-123-loop-clauses-in-the-head.md)), and which `for` sources the verifier walks grows in 0.3.x without a surface change ([`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md)). `gen` and
`coro` ship in 0.3 (maintainer, 2026-12-08); a gate miss means more repair
rounds, and a slip moves the freeze and v0.3.0, not the features. **Not in v0.3.0,
and placed in 0.3.x below:**
[`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md), DEFAULT_ON_VERIFICATION
S6b, which after D14 is `proved_checks` defaulting to `Erase` and deletes nothing,
ZIG_STYLE_ALLOCATORS A5. Written specs by default (S6d), erase by default (S6b) and proved by default (PROVED_BY_DEFAULT S7) wait for the kernel path to reach parity (PROOF_KERNEL K6); none has a release.

**No new accepted origin surface until the borrow checker has a second opinion** ([`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md), accepted 2026-12-22). The checker's holes come from where its checks run (inside AST evaluation, once per lowering), not from its rules, and each new accepted form adds sinks. So a loan-facts pass is built beside it, and until its nightly run exists (B3, v0.3.1) nothing widens what origins accept: P1b-2, P4 to P7 and the rest of P2 of [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md), the rest of N2 ([`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md)) and Origin projection (#2404) wait behind it. Its steps before v0.3.0 (A0, A1 and B0) are in the rows above.

## After v0.3.0: the 0.3.x series

**There is no v0.4.x** (maintainer, 2026-12-22; [`VERDICTS-128`](verdicts/VERDICTS-128-the-0-3-x-series.md)). Every future item is in a v0.3.x release below, in the unscheduled list, or closed, and the patch number counts up as 0.2's did. A row is a target, as above: what is gated is the sentence the release's notes may say (last column), and a release cut without it leaves the rest of its theme to the next row.

**The main theme of the series is the correctness of a program that a model wrote** (maintainer, 2026-12-22: "The goal is to guarantee the correctness of program written by LLm"). The verification audit of the same day measured what stands between a green build and a correct program; VERDICTS-128 records its findings, its steps 1 to 7 and its questions Q1 to Q9 for the maintainer. From PROOF_KERNEL K0 to K6 nothing is proved: a contract is an assert, and an assert checks only the inputs that some run supplies, in tests the same model wrote. So each firm release adds one check that the author model did not write: what the package assumes (v0.3.1), inputs nobody chose (v0.3.2), the strength of the contract itself (v0.3.3). The compiler is the largest part of what has to be trusted, so soundness is the other half of the first release, and a job that compiles generated programs runs from then on. Proof for every input arrives on the kernel track, with no date. Three things stay with a person, and no release claims them: that the spec says what was asked, that it is complete, and that a waiver is honest.

Beside the theme, each in its own lane, the order is: what lets a model write correct Yo in fewer rounds; then the compiler's own time and memory; then reach. A started item goes before a new one. An item marked "pending Q*n*" is planned as the audit recommends and waits for the maintainer's answer to that question.

**Changing the surface in 0.3.x.** v0.3.0 starts the 0.3 surface and does not close it: no later series exists to hold a break for, and Yo has no user outside this repository and its example projects (`AGENTS.no-compat-shims`). A change that rejects a program v0.3.0 accepts, or changes what it means, lands in a 0.3.x release when it has (1) a `decided` row in [`DECISIONS.tsv`](DECISIONS.tsv), (2) a `yo fix` migration where the rewrite is mechanical, and otherwise a coded diagnostic that names the repair, (3) the pack, both manuals and `yo explain` changed in the same PR, and (4) a bullet under `### Breaking changes` in that release's notes. The fix of an S1 needs only (4) and waits for nothing. An addition answers the three admission questions of [`AUSTRAL_ADOPTION_CANDIDATES`](backlog/AUSTRAL_ADOPTION_CANDIDATES.md) §5.3 (AU16) and raises the surface baseline in the same PR. The rule is decided again when the first package or C consumer from outside exists (the triggers of [`PACKAGE_SOURCES_AND_MIRRORS`](backlog/PACKAGE_SOURCES_AND_MIRRORS.md) stage 3 and of [`STABLE_C_ABI`](backlog/STABLE_C_ABI.md)).

### Firm: v0.3.1 to v0.3.3

| Release | Theme: the check it adds | Items of the theme | Beside it, by lane | Depends on | Its notes may say, when |
| --- | --- | --- | --- | --- | --- |
| v0.3.1 | **Sound, and nothing assumed silently** | *The compiler.* Every S1 open at v0.3.0 is closed (11 are open on 2026-12-23), and each one the re-probe finds; the open column of [`OWNERSHIP_BORROWING_ORIGINS_AUDIT`](backlog/OWNERSHIP_BORROWING_ORIGINS_AUDIT.md) §3 is emptied (15 docs) and the audit archived; [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md)'s tail (ArrayLen, Phase 6 step 4, trial fidelity); std's generic bodies are checked uninstantiated (`issues/questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md`); a nightly job compiles generated safe programs under the sanitizers, two C compilers and two optimization levels and files what it finds (step 5; it runs from here on); the loan-facts pass ([`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md) B1 to B3): one walk turns each evaluated body into steps, places, loans and flows, a solver reads only those, and the nightly job runs it beside the checker as a second opinion that decides nothing, with a ledger row for each disagreement and codegen's drop points compared with the facts'. If the release is too full, TYPE_SYSTEM_SOUNDNESS's tail moves to v0.3.2 and this stays. *The package.* `yo audit` and a committed `assumptions.tsv`: each `assumed()` clause, function that holds `unsafe(...)`, `extern` and `c_include` declaration, spec-baseline line, clause that cannot run and exported function with no contract, the hash of each exported contract, and the test names; `yo build` fails when the file and the tree differ (step 1; it takes in [`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md) RV-1's counts). `yo doc` gains a contract section for each function: Requires, Ensures and Decreases, one clause per line in its Yo text, each with the manifest's status word, and a function with no contract says so (CR-1 of RV-5; v0.2.94 may take it with S6c's checker). Clauses begin to run under `yo test` (step 2, finished in v0.3.2; pending Q3). std's written specs start, as VERDICTS-129 rules, on its exported API in order of use (the scope is pending Q4), with the run-time cost of the asserts measured on the first hot module | *Language:* `x.narrow(T)` and `x.truncate(T)` ([`LANGUAGE_FEATURE_CANDIDATES`](backlog/LANGUAGE_FEATURE_CANDIDATES.md) N9); [`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md) AG-1 behind its abort, benchmark and eval gates; the handler literal ([`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md) LH-3) only if its eval LH-E shows a gain; the surface ratchet, its baseline taken at v0.3.0 (AU16). *Kernel:* [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md) K4 starts, with K2 or KS if one missed v0.3.0; [`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md) VF-1 if it slipped. *std:* [`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md) P3 (owned number formatting and parsing, two S2s). *Performance:* the re-baseline ([`PARALLEL_COMPILATION`](backlog/PARALLEL_COMPILATION.md) P0) and what is left of [`EVALUATOR_PERFORMANCE`](backlog/EVALUATOR_PERFORMANCE.md) §6's v0.2.92 and v0.2.93 rows | The S1 lanes of v0.2.93 and v0.2.94; for the loan-facts pass, B0's design doc (v0.2.94); for the manifest, UA-A (the unsafe count per function) and S6c's checker; for std's specs, a seed that carries v0.2.94's E0928 change | Claim (S), "safe code that the checker accepts has no memory-safety hole" ([`VALUES_AND_OWNERSHIP`](reference/VALUES_AND_OWNERSHIP.md) §10): `scripts/test7.sh` passes on the release candidate and no S1 is open at the tag; whether it also waits for 14 clean nights of the second opinion is open (`issues/questions/2026-12-22-may-v0-3-1-claim-soundness-before-the-second-opinion-has-run-clean.md`; the audit recommends that it does). "Nothing a package assumes changes silently": 12 of 12 scripted evasion edits fail `yo build` with the line named, and 0 of 10 refactors change the file |
| v0.3.2 | **Checked on inputs nobody chose** | In a test build, and only there, every clause runs: `==>`, a quantifier bounded by its clause, a `logic` call and the ghost collections execute, and a `law` becomes a property (step 2; pending Q3). `yo test --props`: inputs generated by type for every contracted function and every law, a small exhaustive scope and then random from a printed seed, under the sanitizer and a step budget; a failure is shrunk and appended to a regression file as a Yo test; a function with no contract is run for traps (step 3; AGENT_ONLY_POSITION RV-2; it may finish in v0.3.3) | *Fewer rounds:* a spelling a model writes by reflex from another language gets a coded diagnostic with a unique repair (TD-2); repair tiers (FL-4); `yo gate` (FL-5); E0601 says which type is the declared one ([`ROC_ADOPTION_CANDIDATES`](backlog/ROC_ADOPTION_CANDIDATES.md) RO17); a failed compile-time check is reported at the caller's line (RO14, [`SILK_ADOPTION_CANDIDATES`](backlog/SILK_ADOPTION_CANDIDATES.md) SK14); warnings with a unique repair for an unused import (SK13, [`UNISON_ADOPTION_CANDIDATES`](backlog/UNISON_ADOPTION_CANDIDATES.md) UN18) and for a `&mut` parameter that is only read (SK3); `todo()` reports the expected type and the values that fit (LANGUAGE_FEATURE_CANDIDATES N4, and Rust L4 in its §9); `expect_panic` (N8); `dbg(&x)` (RO22); `yo test` compiles the blocks of doc comments (UN26); `main` may return a `Result` (SK5); a borrowed `for` over an array (N16), tuples of five or more (N5), a computed generic value in a user type constructor (N6). *Language:* ASYNC_GENERATORS AG-2 and AG-3. *std:* NO_LIBC_BY_DEFAULT P7 (the async DNS resolver, two S2s). *Performance:* the two censuses of EVALUATOR_PERFORMANCE (EP11 (b), EP12) | `yo test --timeout` (SK10, v0.2.93) as the step budget; `Type.build` (built in v0.2.89); for *Fewer rounds*, TD-1's ranking and the evals corpus (AGENT_ONLY_POSITION §10, B4; `scripts/eval/surface` is its start) | "Every clause that can run is run, on inputs its author did not choose": of three seeded wrong bodies for each contracted function of `tests/spec/fixtures/valid` and `std/collections`, at least 80% are found within 10 CPU-seconds per function, and at most 10% of the clauses K0 counts `unchecked` stay so. *Fewer rounds* has no sentence of its own until a model run is approved |
| v0.3.3 | **A weak contract is named** | `yo test --strength`: for each contracted function the degenerate bodies its result type admits (the default value, an argument, `.None`, an early `.Err`), then mutants of its body, each run on v0.3.2's inputs; killed by the contract, killed by a test only, or survived, with `restated` and clause coverage beside the rate; an exported function whose contract a degenerate body satisfies is `weak`, and the number goes in the manifest and may not fall (step 4; it may finish in v0.3.4). The spec page, `yo context --spec <package>`: the exported surface with its contracts and laws, the thing a person reads, from the renderer `yo doc` uses (RV-5; whether anyone reads it is Q1). Under a clause with a quantifier or `==>` it shows the clause's structure in fixed words with every atom left in Yo (CR-2), and under a contract the degenerate bodies that also satisfy it and a result it refuses, from this release's runs (CR-3). std's exported contracts are re-admitted by this number: a `weak` one is strengthened or removed (pending Q4) | *Fast check:* std's bodies are checked on demand (EVALUATOR_PERFORMANCE EP12, D4) and a bounds-checked generic body is not evaluated again for each instantiation (EP11 (b), D3), each behind its census; forked `check <dir>` (EP16; PARALLEL_COMPILATION P4 step 2); the LSP revalidates per definition (EP17); the self-build compiles its C in chunks (P2) and emits it from forked workers (P3); interned type ids, symbols and the compiler's own hasher start here and go on, with no surface change (EP9 steps B and C, EP10, EP8, EP4 step 2); memory: the holder census (EP18), then the levers it ranks in [`EVALUATOR_MEMORY_REDUCTION`](backlog/EVALUATOR_MEMORY_REDUCTION.md) §8.3 and [`CODEGEN_MEMORY_REDUCTION`](backlog/CODEGEN_MEMORY_REDUCTION.md); `yo check --costs` (SK11) | v0.3.2's `--props`; for *Fast check*, v0.3.1's baseline and v0.3.2's censuses (a census under half ends EP11 (b)) | "A weak contract on an exported function is named": of 40 contracts labelled before the tool exists (10 each strong, weak, vacuous and restated), at least 36 are classified as labelled. For *Fast check*: the latency table of RO16, v0.3.0 against v0.3.3, and the instruction, allocation and memory ratchets only fall |

**What a release may say of a program.** Until K6: it is consistent with its stated contracts on every input that was tried, and it stops where it is not. After K6: a proved clause holds for every input, on every call that returns, for code the walk reaches. A loop that never advances, a stub that panics and an addition that traps satisfy every contract, so "terminates" and "does not trap" are said only where a test budget or a proof says them. "Correct" needs a person who read the spec page (Q1).

**The kernel track runs beside every release**, on [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md)'s own steps (step 7): K4 (obligations as Lean propositions; Z3 leaves CI), the ceiling measurement, K5 (the search passes), and K6 when the parity count has held at 100% for a week. K3 (Mathlib) comes after K4, when a proof wants a lemma from it (pending Q6; it changes v0.2.94's row). A function the kernel path calls proved keeps its asserts under `yo test`, for good: after K4 a proof and a run that disagree are the only detector of a wrong obligation (pending Q5). At K6: the degenerate-body check is repeated with the prover; trap-freedom, overflow included, becomes an obligation for exported functions (`issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md`); a counter-example is printed as a Yo test. After K6, each on its own gates and none with a release: written specs by default ([`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md) S6d, added by VERDICTS-129: K6, std's baseline at 15% waivers or under, and the eval; how the audit changes T2 and T3 is in VERDICTS-128, pending Q4 and Q9); erasure as a setting a release artifact asks for, not a default (S6b; pending Q5); the subset's growth ([`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md) stages A to C; VERIFIED_FOR_LOOPS VF-2 to VF-4; contracts for closures, LANGUAGE_FEATURE_CANDIDATES N1, as a design doc first); [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md)'s ladder, suspended until std's exported API is done; then proved by default (S7: PD1 to PD9). [`PROVEN_CORE`](backlog/PROVEN_CORE.md)'s rungs are a track of their own with no release; P3 checks K4's propositions.

**Not scheduled: the eval** (step 6). It measures escaped bugs, programs that pass the gate and are wrong, per arm: the pack alone, contracts written with the body, contracts written first by another session, and that with the reports of steps 3 and 4 fed back. It calls models (about 100 USD) and is not approved (Q8). Three things wait for it: condition T3 of S6d, a kill-rate floor for `weak` above "a degenerate body satisfies it", and whether the pack teaches writing the spec first in a second session. Its seeded half needs no model and is the acceptance test of steps 3 and 4 above.

### Then, in this order (themes, not releases)

A theme takes the releases its gate needs. None has a number or a date, and the order may change when a firm row ends.

1. **Rust-parity borrows.** It starts with B4 of [`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md): the loan-facts pass decides, and the checker's tables, look-ahead, loop replay and pins are deleted (its gate: B3 has run 14 nights, every disagreement has a ledger row and none of the kind "the checker accepts, the pass rejects" is open; the pass costs at most 10% of `check ./src`, or it stays a CI job). Then, each as steps on the pass: [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md) P6 (scoped threads), P7 (lending iterators), the rest of P2 and P4, P5 (`Rc(&T)`) with the container walls of [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md) (N2c to N2e), P1b-2, which is designed on it, and Origin projection (#2404). Gate: `tests/origins/rust/DIVERGENCES.tsv` has no row "rejected pending a parity item"; the positioning line then says parity.
2. **The agent loop.** A resident checker behind the one-shot commands (AGENT_ONLY_POSITION FL-1; EVALUATOR_PERFORMANCE EP13) with a replay differential in CI (SK12); `yo diff <rev>`, which classes a change as contract, body or both (FL-3); the ambient report and totality in `yo context` (SG-1, SG-3, SG-4; [`EFFECT_TS_ADOPTION_CANDIDATES`](backlog/EFFECT_TS_ADOPTION_CANDIDATES.md) FX6 step 2), then a capability column in the manifest; `yo rename` and `yo context --dependents` (UN12, UN15); test selection by import closure (UN8 (a) and (b)); a seeded order for the ready queue under `yo test`; pinned checks (DC-2); DM-2 to DM-5. Gate: each item's own measure in AGENT_ONLY_POSITION §3. FL-2, RV-3b and TD-3 follow it on their thresholds.
3. **Executors.** [`USER_DEFINED_IO_EXECUTORS`](backlog/USER_DEFINED_IO_EXECUTORS.md) EX-1, EX-2 (`io.spawn_send`), EX-3 (`std/async/executor`, the simulation executor `std/io/sim`, a blocking `Io`), then the root `global_io` and the strict check that a task waits only on its own executor (§16); a blocking await that nothing can complete panics (`issues/questions/2026-12-17-should-a-blocking-await-that-nothing-can-complete-stop-with-a-panic.md`). Gate: EX-3's two in-tree executors. Its target was v0.3.2 to v0.3.4 until 2026-12-22.
4. **Fast programs.** [`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md) CP0 (the counters), then CP2f (a range pass over the overflow and index guards: the measured integer-loop gap to Rust); the cost of the run-time asserts, from v0.3.1's measurement on std. Gate: CP0's numbers, published before and after.
5. **No libc on Linux** (v0.4.0's theme until 2026-12-22). NO_LIBC_BY_DEFAULT P0, P0b, P1, P2, P4, P4b, P5, P6 and P8, then P9, the flip to `--libc auto`; [`ZIG_STYLE_ALLOCATORS`](backlog/ZIG_STYLE_ALLOCATORS.md) A5 decided, go or no-go, beside it. Gate: NO_LIBC_BY_DEFAULT §5's byte-identical no-libc battery leg.
6. **Packages.** The package boundary and the orphan rule decided (`issues/questions/2026-12-16-should-yo-have-a-package-boundary-and-an-orphan-rule.md`; LANGUAGE_FEATURE_CANDIDATES N2); a dependency is sealed unless its consumer lists more, the capability allow list per package (ROC_ADOPTION_CANDIDATES RO1, on AGENT_ONLY_POSITION SG-2); PACKAGE_SOURCES_AND_MIRRORS stage 2 (tarball sources, a mirror chain, `yo cache export` and `yo cache verify`); the manifest's `yo` version is enforced (`issues/questions/manifest-package-yo-msrv-field-is-parsed-but-never-enforced.md`). Gate: all four before a package from outside exists.

**Breaking changes waiting for a verdict**, each of which then lands under the rule above: `T(x)` traps on a value that does not fit (`issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md`); `Shl(Self)` and `Shr(Self)` leave the integers (`issues/questions/2026-12-05-should-the-integers-keep-shl-self-and-shr-self.md`); a `-> &T` call result is read with `.*` (`issues/questions/2026-12-12-a-call-result-reads-its-referent-without-a-deref.md`); an argument for a defaulted parameter is passed by label (`issues/questions/2026-12-07-should-an-argument-for-a-defaulted-parameter-be-passed-by-label-only.md`); `assumed()` is legal only on a function that holds `unsafe(...)` (Q7; today it is legal on any function); the renames of [`MODULE_PREFIX_STUTTER_REMAINDER`](backlog/MODULE_PREFIX_STUTTER_REMAINDER.md).

**Filler, in any release** (lane F; std or tools only): HTTP server keep-alive ([`ASYNC_DEADLINE_COMBINATOR`](backlog/ASYNC_DEADLINE_COMBINATOR.md)); [`RAW_AND_FENCED_STRING_LITERALS`](backlog/RAW_AND_FENCED_STRING_LITERALS.md); JSON helpers over the shape forms ([`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-J); `TaskScope`, `try_join_all`, `retry` and `Backoff` ([`COMPOSABLE_EFFECTS`](backlog/COMPOSABLE_EFFECTS.md) CE-1); `Wrapping(T)` and `Saturating(T)` (N15); the rows marked "std filler" in LANGUAGE_FEATURE_CANDIDATES §9; typed HTTP and TLS errors (`issues/questions/2026-12-09-should-std-type-the-http-and-tls-errors.md`); the follow-ups of the [`SEED_VERSION_AUTOMATION`](backlog/SEED_VERSION_AUTOMATION.md) ledger.

### Not in 0.3.x

| Item | Why |
| --- | --- |
| A sentence that calls a program "correct" when no person has read its spec; proofs about interleavings; C validated against the source for each compilation (PROVEN_CORE P4) | The audit: intent enters only through a person's words; the other two are out of reach for this series |
| The contract sweep of `src/` (6,451 functions), and of std's private helpers (pending Q4) | The audit: a compiler's correctness is not a set of per-function postconditions, each clause is a run-time cost in every build, and the generated-program job covers the same risk; their baseline lines stay as recorded debt |
| A gate on the presence of a spec in place of its strength; a second model's review as a gate; contract mutants judged by a prover before K6 (AGENT_ONLY_POSITION RV-3a) | The audit: presence is what a model satisfies first; a reviewer model shares the writer's blind spots; no build proves before K6 |
| Erase by default as a goal (pending Q5) | The assert is the only check on the emitted C, and no measurement shows a need for the speed |
| A public mirror, a static index and `yo publish` (PACKAGE_SOURCES_AND_MIRRORS stages 3 and 4) | Their triggers: about twenty, then about fifty, packages by other people |
| Homebrew, Scoop, deb, rpm and nix channels ([`PACKAGE_MANAGER_DISTRIBUTION`](backlog/PACKAGE_MANAGER_DISTRIBUTION.md)) | Each waits for a first request; `install.sh` and `yo version` serve until then |
| [`STABLE_C_ABI`](backlog/STABLE_C_ABI.md) | Waits for the first Yo library shipped to another language |
| [`GITHUB_LINGUIST_SUPPORT`](backlog/GITHUB_LINGUIST_SUPPORT.md) | Linguist's popularity bar is not met |
| [`DIRECT_WASM_BACKEND`](backlog/DIRECT_WASM_BACKEND.md) | Researched; the route through C works; no verdict on its §3 |
| [`SICP_IN_YO`](archive/SICP_IN_YO.md) | A writing project, not language work; archived, its open std gaps are in LANGUAGE_FEATURE_CANDIDATES §9 |
| [`RF2_USER_DERIVE`](backlog/RF2_USER_DERIVE.md) | Parked by VERDICTS-99 until a real trait with many implementing types asks |
| COMPOSABLE_EFFECTS beyond the error channel and CE-1 | Undecided, and it must not weaken verification |
| Must-consume types (N3), `defer` and `errdefer`, error return traces, half-open ranges (N14), `Secret(T)` (N11), lock ranks (N12), a static stack bound (N10), a restricted `Io` (N7) | Open questions or investigations: each adds surface and none has its evidence yet. One that is adopted enters a row |
| [`COMPTIME_METAPROGRAMMING_AUDIT`](backlog/COMPTIME_METAPROGRAMMING_AUDIT.md) C1, C2, C4, C7 and C8 | No consumer; C3's premise went with the quote layer |
| A threaded evaluator (PARALLEL_COMPILATION P5), a migrating executor (USER_DEFINED_IO_EXECUTORS EX-4), Windows without the CRT and freestanding targets (NO_LIBC_BY_DEFAULT P10) | Each waits for the measurement its plan names |
| Async coroutines | Not planned ([`COROUTINES`](reference/COROUTINES.md) Q7) |
| The candidate catalogues (`plans/README.md`) and LANGUAGE_FEATURE_CANDIDATES §9 | Pull-only: an item enters a row when a row needs it |

## Lanes after VBD

Six lanes, at most four at once
([`backlog/POST_VBD_PLAN.md`](backlog/POST_VBD_PLAN.md)):

- **A. Soundness.** [`TYPE_SYSTEM_SOUNDNESS`](backlog/TYPE_SYSTEM_SOUNDNESS.md);
  the walls VBD dropped in [`REFERENCES_AND_ORIGINS`](backlog/REFERENCES_AND_ORIGINS.md),
  then the loan-facts pass ([`VERDICTS-130`](verdicts/VERDICTS-130-the-borrow-checker-and-a-loan-facts-pass.md): B1 to B3 in v0.3.1, no new accepted origin surface before B3), then scoped threads and lending iterators (P6, P7 of [`BORROW_CHECKER_COMPLETENESS`](backlog/BORROW_CHECKER_COMPLETENESS.md); #2404) on it, the first theme after v0.3.3.
  Generators ([`GENERATORS`](reference/GENERATORS.md)): G-4 in v0.2.90. Coroutines
  ([`COROUTINES`](reference/COROUTINES.md)): C-1 and C-3 in v0.2.89, C-2 and
  C-4 in v0.2.90. Async generators
  ([`ASYNC_GENERATORS`](backlog/ASYNC_GENERATORS.md)): AG-1 in v0.3.1. Lexical handlers
  ([`LEXICAL_HANDLERS`](backlog/LEXICAL_HANDLERS.md)): a handler is a trait
  value passed by argument and proved against its interface's contract
  (v0.2.88, with GCM-4), a resuming one is a `coro` and its driver, the
  handler literal `impl(closure)` in v0.3.1 if its eval shows a gain; no new
  control mechanism. User derivation as shape forms
  ([`EXTENSIBLE_DERIVE`](backlog/EXTENSIBLE_DERIVE.md) RF-1b, v0.2.89).
- **B. Runtime.** Allocation-free async ([`ALLOCATION_FREE_ASYNC`](reference/ALLOCATION_FREE_ASYNC.md)),
  `global_allocator`, and no libc by default
  ([`NO_LIBC_BY_DEFAULT`](backlog/NO_LIBC_BY_DEFAULT.md),
  [`ZIG_STYLE_ALLOCATORS`](backlog/ZIG_STYLE_ALLOCATORS.md)). A direct
  WebAssembly backend ([`DIRECT_WASM_BACKEND`](backlog/DIRECT_WASM_BACKEND.md)):
  researched, unscheduled.
- **C. Performance.** Compiler memory and time
  ([`EVALUATOR_MEMORY_REDUCTION`](backlog/EVALUATOR_MEMORY_REDUCTION.md),
  [`CODEGEN_MEMORY_REDUCTION`](backlog/CODEGEN_MEMORY_REDUCTION.md),
  [`PARALLEL_COMPILATION`](backlog/PARALLEL_COMPILATION.md)) and the generated
  code ([`CODEGEN_PERFORMANCE`](backlog/CODEGEN_PERFORMANCE.md)). The default
  verification mode's overhead on `check ./src`
  ([`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md) §4 G3, D16)
  is no longer an item: after PROOF_KERNEL K0 no build runs a solver.
- **D. Docs and agents.** The agent loop and an evals corpus
  ([`AGENT_ONLY_POSITION`](backlog/AGENT_ONLY_POSITION.md), §3 and §10).
  A SICP edition ([`SICP_IN_YO`](archive/SICP_IN_YO.md), audited 2026-12-03)
  is feasible as a writing project and is **not scheduled**; its two
  prerequisites were filed as S2 bugs.
- **E. Verification.** Contracts on every function, checked at run time
  ([`DEFAULT_ON_VERIFICATION`](backlog/DEFAULT_ON_VERIFICATION.md), as
  [`PROOF_KERNEL`](backlog/PROOF_KERNEL.md) K0 amends it: Z3 leaves the product
  in v0.2.92 with `yo verify`, and stays CI's oracle, as tests only, until K4). A proof kernel for Lean 4's type theory,
  written in Yo (PROOF_KERNEL, decided 2026-12-19: K1 big naturals, K2 the Lean
  Kernel Arena's suite, KS a spike of K4 and K5 that measures the search, K3
  Mathlib checked from Lean's export, K4 obligations as
  Lean propositions and Z3 deleted, K5 the search passes, K6 parity: `yo check`, `yo compile` and `yo build` prove on the kernel path (K-D7)). After K6,
  written specs by default (S6d), erase by default (erasure is a build setting, D14)
  ([`SAFE_MODE`](backlog/SAFE_MODE.md),
  [`SELF_VERIFICATION`](backlog/SELF_VERIFICATION.md)), then proved by default
  ([`PROVED_BY_DEFAULT`](backlog/PROVED_BY_DEFAULT.md): the flip when the tree is clean on the kernel path); every `for` walks ([`VERIFIED_FOR_LOOPS`](backlog/VERIFIED_FOR_LOOPS.md): ranges VF-1, then `&mut` walks, any `Iterator`, maps and sets in stage B); a proved core
  ([`PROVEN_CORE`](backlog/PROVEN_CORE.md)). In 0.3.x the lane's first work needs no prover:
  the assumptions manifest, clauses that run under `yo test`, generated inputs and
  contract strength ("After v0.3.0", steps 1 to 4), with the generated-program job
  against the compiler in lane A (step 5).
- **F. std and reach.** [`STD_RUST_ALIGNMENT`](backlog/STD_RUST_ALIGNMENT.md),
  [`STABLE_C_ABI`](backlog/STABLE_C_ABI.md),
  [`GITHUB_LINGUIST_SUPPORT`](backlog/GITHUB_LINGUIST_SUPPORT.md), a package
  registry ([`PACKAGE_MANAGER_DISTRIBUTION`](backlog/PACKAGE_MANAGER_DISTRIBUTION.md)),
  [`SEED_VERSION_AUTOMATION`](backlog/SEED_VERSION_AUTOMATION.md).

## Non-goals

- Out-competing Rust's zero-overhead abstractions or C's manual control.
- Region lifetimes in the surface language: an origin is a set of places
  ([`backlog/REFERENCES_AND_ORIGINS.md`](backlog/REFERENCES_AND_ORIGINS.md)).
- Runtime dependent types ([`reference/DEPENDENT_TYPES_POSITION.md`](reference/DEPENDENT_TYPES_POSITION.md)).
- A native or LLVM backend.
- An SMT solver in the product, a tactic language, or a logic of Yo's own for
  proofs: a proof is a term of Lean 4's theory, checked by a kernel written in
  Yo ([`backlog/PROOF_KERNEL.md`](backlog/PROOF_KERNEL.md), which reverses the
  non-goal this line held until 2026-12-19, "A self-hosted prover").
- Moving a started async task between threads.
