# The 0.3.x series: the items of each release and theme after v0.3.0

**Status: PLAN, moved out of [`ROADMAP`](../ROADMAP.md) on 2026-12-25 so that the roadmap stays one line per item.**
The roadmap names the releases and the themes in order. This file lists what each holds, what it waits for, and
what its release notes may say. The reasons for the order, the maintainer's instructions and the open questions
Q1 to Q9 are in [`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md). Each item's design is in the doc
it links.

"Pending Q*n*" marks an item planned as the verification audit recommends, which waits for the maintainer's
answer to that question of VERDICTS-128.

## 1. Rules

- **A row is a target.** What is gated is the sentence the release's notes may say. A release cut without it
  leaves the rest of its theme to the next row.
- **No release is v0.4.x.** The patch number counts up, as 0.2's did. An item is in a release, in a theme, on
  the filler list, on the unscheduled list (§8), or closed.
- **The order beside the main theme**, each in its own lane: what lets a model write correct Yo in fewer rounds,
  then the compiler's own time and memory, then reach. A started item goes before a new one.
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

## 2. v0.3.1: sound, and nothing assumed silently

**The compiler.**

- Every S1 open at v0.3.0 is closed, and each one the re-probe finds.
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
  the reference. Its gate, B3, is met before v0.3.0; it is placed here because the YIR campaign has the lanes until then.

**The package.**

- `yo audit` and a committed `assumptions.tsv` (step 1; it takes in
  [`AGENT_ONLY_POSITION`](AGENT_ONLY_POSITION.md) RV-1's counts). The file lists each `assumed()` clause, function
  that holds `unsafe(...)`, `extern` and `c_include` declaration, spec-baseline line, clause that cannot run and
  exported function with no contract, the hash of each exported contract, and the test names. `yo build` fails when
  the file and the tree differ.
- `yo doc` gains a contract section for each function: Requires, Ensures and Decreases, one clause per line in its
  Yo text, each with the manifest's status word. A function with no contract says so (CR-1 of RV-5; v0.2.94 may
  take it with S6c's checker).
- Clauses begin to run under `yo test` (step 2, finished in v0.3.2; pending Q3).
- std's written specs start, as VERDICTS-129 rules, on its exported API in order of use (the scope is pending Q4),
  with the run-time cost of the asserts measured on the first hot module.

**Beside it.**

- *Language:* `x.narrow(T)` and `x.truncate(T)` ([`LANGUAGE_FEATURE_CANDIDATES`](LANGUAGE_FEATURE_CANDIDATES.md)
  N9); [`ASYNC_GENERATORS`](ASYNC_GENERATORS.md) AG-1 behind its abort, benchmark and eval gates; the handler
  literal ([`LEXICAL_HANDLERS`](LEXICAL_HANDLERS.md) LH-3) only if its eval LH-E shows a gain; the surface ratchet,
  its baseline taken at v0.3.0 ([`AUSTRAL_ADOPTION_CANDIDATES`](AUSTRAL_ADOPTION_CANDIDATES.md) AU16).
- *Kernel:* [`PROOF_KERNEL`](PROOF_KERNEL.md) K4 starts, and KE2 (a call whose `requires` is proved skips the entry
  check); KS and KE if either missed v0.3.0; [`VERIFIED_FOR_LOOPS`](VERIFIED_FOR_LOOPS.md) VF-1.
- *std:* [`NO_LIBC_BY_DEFAULT`](NO_LIBC_BY_DEFAULT.md) P3 (owned number formatting and parsing, two S2s).
- *Performance:* the re-baseline ([`PARALLEL_COMPILATION`](PARALLEL_COMPILATION.md) P0) and what is left of
  [`EVALUATOR_PERFORMANCE`](EVALUATOR_PERFORMANCE.md) §6's v0.2.92 and v0.2.93 rows.

**Waits for** the S1 lanes of v0.2.94 and B4 (v0.2.96); for the manifest, S6c's checker; for std's specs, a seed that
carries v0.2.94's E0928 change.

**Its notes may say:**

- Claim (S), "safe code that the checker accepts has no memory-safety hole"
  ([`VALUES_AND_OWNERSHIP`](../reference/VALUES_AND_OWNERSHIP.md) §10), when `scripts/test7.sh` passes on the release
  candidate and no S1 is open at the tag. Whether it also waits for clean runs of the pass is
  [open](../../issues/questions/2026-12-22-may-v0-3-1-claim-soundness-before-the-second-opinion-has-run-clean.md);
  the audit recommends that it does. The question was written when the pass was to be a second opinion. From v0.2.96
  the pass is the checker, so what the claim can wait for is that the generated-program job and the probing lanes
  find no hole in the pass.
- "Nothing a package assumes changes silently", when 12 of 12 scripted evasion edits fail `yo build` with the line
  named, and 0 of 10 refactors change the file.

## 3. v0.3.2: checked on inputs nobody chose

- In a test build, and only there, every clause runs: `==>`, a quantifier bounded by its clause, a `logic` call and
  the ghost collections execute, and a `law` becomes a property (step 2; pending Q3).
- `yo test --props`: inputs generated by type for every contracted function and every law, a small exhaustive scope
  and then random from a printed seed, under the sanitizer and a step budget. A failure is shrunk and appended to a
  regression file as a Yo test. A function with no contract is run for traps (step 3; AGENT_ONLY_POSITION RV-2; it
  may finish in v0.3.3).

**Beside it.**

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
- *std:* NO_LIBC_BY_DEFAULT P7 (the async DNS resolver, two S2s).
- *Performance:* the two censuses of EVALUATOR_PERFORMANCE (EP11 (b), EP12).

**Waits for** `yo test --timeout` (SK10, in v0.2.93) as the step budget; `Type.build` (in v0.2.89); for *Fewer
rounds*, TD-1's ranking and the evals corpus (AGENT_ONLY_POSITION §10, B4; `scripts/eval/surface` is its start).

**Its notes may say** "every clause that can run is run, on inputs its author did not choose", when, of
three seeded wrong bodies for each contracted function of `tests/spec/fixtures/valid` and `std/collections`, at least
80% are found within 10 CPU-seconds per function, and at most 10% of the clauses K0 counts `unchecked` stay so. *Fewer
rounds* has no sentence of its own until a model run is approved.

## 4. v0.3.3: a weak contract is named

- `yo test --strength`: for each contracted function the degenerate bodies its result type admits (the default
  value, an argument, `.None`, an early `.Err`), then mutants of its body, each run on v0.3.2's inputs. Each is
  killed by the contract, killed by a test only, or survived; `restated` and clause coverage stand beside the rate.
  An exported function whose contract a degenerate body satisfies is `weak`. The number goes in the manifest and may
  not fall (step 4; it may finish in v0.3.4).
- The spec page, `yo context --spec <package>`: the exported surface with its contracts and laws, the thing a person
  reads, from the renderer `yo doc` uses (RV-5; whether anyone reads it is Q1). Under a clause with a quantifier or
  `==>` it shows the clause's structure in fixed words with every atom left in Yo (CR-2). Under a contract it shows
  the degenerate bodies that also satisfy it and a result it refuses, from this release's runs (CR-3).
- std's exported contracts are re-admitted by this number: a `weak` one is strengthened or removed (pending Q4).

**Beside it, *Fast check*.**

- std's bodies are checked on demand (EVALUATOR_PERFORMANCE EP12, D4), and a bounds-checked generic body is not
  evaluated again for each instantiation (EP11 (b), D3), each behind its census.
- Forked `check <dir>` (EP16; PARALLEL_COMPILATION P4 step 2); the LSP revalidates per definition (EP17); the
  self-build compiles its C in chunks (P2) and emits it from forked workers (P3).
- Interned type ids, symbols and the compiler's own hasher start here and go on, with no surface change (EP9 steps B
  and C, EP10, EP8, EP4 step 2).
- Memory: the holder census (EP18), then the levers it ranks in
  [`EVALUATOR_MEMORY_REDUCTION`](EVALUATOR_MEMORY_REDUCTION.md) §8.3 and
  [`CODEGEN_MEMORY_REDUCTION`](CODEGEN_MEMORY_REDUCTION.md); `yo check --costs` (SK11).

**Waits for** v0.3.2's `--props`; for *Fast check*, v0.3.1's baseline and v0.3.2's censuses (a census under half ends
EP11 (b)).

**Its notes may say** "a weak contract on an exported function is named", when at least 36 of 40 contracts labelled
before the tool exists (10 each strong, weak, vacuous and restated) are classified as labelled. For *Fast check*:
the latency table of RO16, v0.3.0 against v0.3.3, and the instruction, allocation and memory ratchets only fall.

## 5. The kernel track, beside every release

The steps, gates and targets are [`PROOF_KERNEL`](PROOF_KERNEL.md) §11.2: KY, KR, KE, KE2, then erase by default
(S6b, not before v0.3.2). None holds a release. Beside them go K4 (the rest of the encoder), the ceiling measurement,
K5 (the search passes, in §11.8's order), and K6, when the parity count has held at 100% for a week. Z3 stays in CI
until K6. K3 (Mathlib) comes after K4, when a proof wants a lemma from it (pending Q6). A function the kernel path
calls proved keeps its asserts under `yo test`, for good: a proof and a run that disagree are the detector of a wrong
obligation that needs no solver.

**At K6:** the degenerate-body check is repeated with the prover; trap-freedom, overflow included, becomes an
obligation for exported functions
([question](../../issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md)); a counter-example is
printed as a Yo test.

**After K6**, each on its own gates and none with a release:

1. written specs by default ([`DEFAULT_ON_VERIFICATION`](DEFAULT_ON_VERIFICATION.md) S6d, added by VERDICTS-129: K6,
   std's baseline at 15% waivers or under, and the eval; how the audit changes T2 and T3 is in VERDICTS-128, pending
   Q4 and Q9);
2. the subset's growth: [`PROVED_BY_DEFAULT`](PROVED_BY_DEFAULT.md) stages A to C, VERIFIED_FOR_LOOPS VF-2 to VF-4,
   and contracts for closures (LANGUAGE_FEATURE_CANDIDATES N1, as a design doc first);
3. [`SELF_VERIFICATION`](SELF_VERIFICATION.md)'s ladder, suspended until std's exported API is done;
4. proved by default (PROVED_BY_DEFAULT S7: PD1 to PD9).

[`SAFE_MODE`](SAFE_MODE.md)'s two open pieces go with this track: guards inside an imported module
([`SAFE_MODE_5B`](SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md) Phase 3) with KE, and strict mode (Phase 6) with S7.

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
ends.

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
   *Gate:* EX-3's two in-tree executors.
5. **Fast programs.** [`CODEGEN_PERFORMANCE`](CODEGEN_PERFORMANCE.md) CP0 (the counters), then CP2f (a range pass over
   the overflow and index guards, the measured integer-loop gap to Rust; it is a pass over YIR's `check` statements,
   so it follows v0.2.98); the cost of the run-time asserts, from v0.3.1's measurement on std. *Gate:* CP0's numbers,
   published before and after.
6. **No libc on Linux.** NO_LIBC_BY_DEFAULT P0, P0b, P1, P2, P4, P4b, P5, P6 and P8, then P9, the flip to
   `--libc auto`; [`ZIG_STYLE_ALLOCATORS`](ZIG_STYLE_ALLOCATORS.md) A5 decided, go or no-go, beside it. *Gate:*
   NO_LIBC_BY_DEFAULT §5's byte-identical no-libc battery leg.
7. **Packages.** The package boundary and the orphan rule decided
   ([question](../../issues/questions/2026-12-16-should-yo-have-a-package-boundary-and-an-orphan-rule.md);
   LANGUAGE_FEATURE_CANDIDATES N2); a dependency is sealed unless its consumer lists more, the capability allow list
   per package (ROC_ADOPTION_CANDIDATES RO1, on AGENT_ONLY_POSITION SG-2); PACKAGE_SOURCES_AND_MIRRORS stage 2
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
- `TaskScope`, `try_join_all`, `retry` and `Backoff` ([`COMPOSABLE_EFFECTS`](COMPOSABLE_EFFECTS.md) CE-1);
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
| A sentence that calls a program "correct" when no person has read its spec; proofs about interleavings; C validated against the source for each compilation (PROVEN_CORE P4) | The audit: intent enters only through a person's words; the other two are out of reach for this series |
| The contract sweep of `src/` (6,451 functions), and of std's private helpers (pending Q4) | The audit: a compiler's correctness is not a set of per-function postconditions, each clause is a run-time cost in every build, and the generated-program job covers the same risk; their baseline lines stay as recorded debt |
| A gate on the presence of a spec in place of its strength; a second model's review as a gate; contract mutants judged by a prover before K6 (AGENT_ONLY_POSITION RV-3a) | The audit: presence is what a model satisfies first; a reviewer model shares the writer's blind spots; no build proves enough before K6 |
| A public mirror, a static index and `yo publish` (PACKAGE_SOURCES_AND_MIRRORS stages 3 and 4) | Their triggers: about twenty, then about fifty, packages by other people |
| Homebrew, Scoop, deb, rpm and nix channels ([`PACKAGE_MANAGER_DISTRIBUTION`](PACKAGE_MANAGER_DISTRIBUTION.md)) | Each waits for a first request; `install.sh` and `yo version` serve until then |
| [`STABLE_C_ABI`](STABLE_C_ABI.md) | Waits for the first Yo library shipped to another language |
| [`GITHUB_LINGUIST_SUPPORT`](GITHUB_LINGUIST_SUPPORT.md) | Linguist's popularity bar is not met |
| [`DIRECT_WASM_BACKEND`](DIRECT_WASM_BACKEND.md) | Its emitter (W3) is superseded: WebAssembly without Emscripten goes through LLVM ([`LLVM_BACKEND`](LLVM_BACKEND.md) §3.10). Its W2, the lowered form, is LOWERED_IR, in v0.2.95 to v0.2.99. W0 and W1 (its runtime) stay with it |
| [`COALESCING_OPERATOR`](COALESCING_OPERATOR.md) (`a ?? b`) | Paused by the maintainer on 2026-12-24 |
| [`SICP_IN_YO`](../archive/SICP_IN_YO.md) | A writing project, not language work; archived, its open std gaps are in LANGUAGE_FEATURE_CANDIDATES §9 |
| [`RF2_USER_DERIVE`](RF2_USER_DERIVE.md) | Parked by VERDICTS-99 until a real trait with many implementing types asks |
| COMPOSABLE_EFFECTS beyond the error channel and CE-1 | Undecided, and it must not weaken verification |
| Must-consume types (N3), `defer` and `errdefer`, error return traces, half-open ranges (N14), `Secret(T)` (N11), lock ranks (N12), a static stack bound (N10), a restricted `Io` (N7) | Open questions or investigations: each adds surface and none has its evidence yet. One that is adopted enters a release |
| [`COMPTIME_METAPROGRAMMING_AUDIT`](COMPTIME_METAPROGRAMMING_AUDIT.md) C1, C2, C4, C7 and C8 | No consumer; C3's premise went with the quote layer. The `Comptime` storage exclusion comes before C4 and is an [open S3](../../issues/2026-11-08-value-collections-that-own-heap-memory-derive-comptime.md) |
| A threaded evaluator (PARALLEL_COMPILATION P5), a migrating executor (USER_DEFINED_IO_EXECUTORS EX-4), Windows without the CRT and freestanding targets (NO_LIBC_BY_DEFAULT P10) | Each waits for the measurement its plan names |
| The async runtime written in Yo ([`IO_INTERFACE_AND_STD_RUNTIME`](../reference/IO_INTERFACE_AND_STD_RUNTIME.md) §5) | One epoll backend as an experiment, after NO_LIBC_BY_DEFAULT P9 |
| Async coroutines | Not planned ([`COROUTINES`](../reference/COROUTINES.md) Q7) |
| The candidate catalogues ([`plans/README.md`](../README.md)) and LANGUAGE_FEATURE_CANDIDATES §2 (SIMD), §4 (rest and prefix patterns), §6 (`Soa`) and §9; the last section of [`FORMAL_VERIFICATION`](FORMAL_VERIFICATION.md) | Pull-only: an item enters a release when a release needs it |
