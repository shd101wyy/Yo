# Yo verifies Yo — the self-verification campaign

> **Archived 2026-12-21 (maintainer).** This is the campaign as written for the Z3 path, kept unchanged: the M0 sweep and ratchet, the SMT encodings of levers L1 to L9, the milestone task lists and estimates, the census and baseline tables, the foundations table, decisions D1 to D5 and the "Order and cost" table. `yo verify`, the strict pragma, `--strict` and the sweep it describes are deleted (PROOF_KERNEL K-D2, K-D7). The successor, [`../backlog/SELF_VERIFICATION.md`](../backlog/SELF_VERIFICATION.md), keeps the claim ladder, the honesty rules and the lever names, and resumes at PROOF_KERNEL K6.

> **Amended 2026-12-19 (maintainer; [`PROOF_KERNEL.md`](../backlog/PROOF_KERNEL.md)):** the ladder's proofs move to the kernel path. Until its K6 a contract in `src/` is a check at run time and Z3 is CI's oracle only, so M1 to M4 have no date. M0's sweep is deleted at K0 with the command it ran (the `verify-src` job, `scripts/verify-src-sweep.sh`, `scripts/bootstrap/verify-src-baseline.tsv`; PROOF_KERNEL K-D7, 2026-12-21): the ladder is measured again on the kernel path. The mutation gate and the distrust lane apply to the walk as before, and to the kernel when it exists.

> **Amended 2026-12-11 ([`VERDICTS-111`](../verdicts/VERDICTS-111-proved-by-default.md)):** the ladder is the `src/` lane of [`PROVED_BY_DEFAULT`](../backlog/PROVED_BY_DEFAULT.md); M3 and M4 are its gate PD3. D1 is replaced by RV-1's count per module, and L8 is PD4a's lever.

> **Trued 2026-12-16:** no longer waiting for VBD, which closed in v0.2.82. Lever L1 landed in v0.2.88 (#2448: `str` and `String` are in the subset). The ladder is now [`PROVED_BY_DEFAULT`](../backlog/PROVED_BY_DEFAULT.md)'s `src/` lane (the amendment above).

> **Trued 2026-11-07 (plans audit after VBD):** Status: ACTIVE, waiting for VBD to finish (v0.2.79). Updated 2026-11-07: M0 landed (verify-src sweep, ratchet, required CI job); M1 (the semantic kernel) is next. The pre-VBD census and baseline are re-recorded after the v0.2.77 parser drop, and D2 is restated for value-typed EvalContext/Environment (#1813).

**ACTIVE 2026-09-18; amended 2026-10-18; rewritten 2026-10-26 for the
post-VBD language.** The maintainer made "the Yo
compiler is verified by Yo's own verifier" a goal (this document started
the same day as a feasibility note in `backlog/`; it was promoted when the
decision was made). It is a selling point only if the claim behind it is
true at every stage, so the campaign is a **ladder of claims**, each
checked in CI the day it is made, each strictly stronger than the last.
The 2026-10-18 amendment adds honesty mechanisms before the
annotation milestones scale up: the **vacuity gate** (a contract that
proves nothing must not count — new section below), **pinned known-answer
rows** behind the M1/M3 consistency proofs, the **re-derived-numbers
rule** for every published claim sentence, a **mutation gate** and a
**distrust lane** over the verifier's own soundness core (Trust section),
and a **rationale string plus trust pins** behind every `assumed()`.
Each item has a row in "Order and cost" below the vacuity section.

The 2026-10-26 rewrite is an **overwrite, not a layer**. The
VALUES_BY_DEFAULT campaign (decisions 17, 42, 43, 46, 47, 48; V2c/V5)
changes what `src/` itself IS while this campaign waits — `ref` objects
become explicit-clone `Rc`, collections become values, `&T`/`&mut T`
carry origins, `Rc` is read-only through handles — and nothing beyond
M0 had started, so the pre-VBD census, baseline framing and lever text
are replaced rather than annotated (the pre-VBD document is in git
history at the revision before this rewrite). Every count below that
still says 2026-09-18 is a pre-VBD measurement the sweep and census
re-derive at V5 Generation B. Companion plans:
[`backlog/FORMAL_VERIFICATION.md`](../backlog/FORMAL_VERIFICATION.md) (the
verifier), [`VALUES_BY_DEFAULT.md`](../archive/VALUES_BY_DEFAULT.md) (the campaign
that re-spells the compiler), [`backlog/REFERENCES_AND_ORIGINS.md`](../backlog/REFERENCES_AND_ORIGINS.md)
(decision 43's origins — the rules L6 and M3 annotate under),
[`backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md)
(B0 `--strict`, B1 `law`, B2 lemmas — this campaign consumes them),
[`reference/MATCHING_LOGIC_RESEARCH.md`](../reference/MATCHING_LOGIC_RESEARCH.md)
(the foundation alternative already assessed).

## The claim ladder

| Milestone | The sentence Yo may print on the box | What must be true |
| --- | --- | --- |
| **M0** | "Every function of the compiler is measured against the verifier; the number cannot go down." | S0 sweep + ratchet in CI; honest report (no vacuous `ok`, canonical ids) |
| **M1** | "Every arithmetic and layout decision the compiler makes about your program is proved against the same model it proves your program with." | comptime integer ops, casts, struct layout, the verifier's own width tables under `Pragma.Verify`, zero `assumed()`; verification fixpoint (seed vs tree) |
| **M2** | "The Yo front end (lexer, parser, formatter) is verified free of runtime errors." | strings, payload enums, exceptions, `Rc` trees as datatypes in the subset; every loop in ~7.6k LOC carries an invariant or is inferred |
| **M3** | "The verifier is verified: the code that checks your proofs is itself proved free of runtime errors, and its encoding is proved consistent with the evaluator." | `src/verifier/` + `src/types/` verified; consistency laws (B1) between CTFE and the SMT encoding |
| **M4** | "Every module of `./src` carries the strict pragma and `yo verify ./src` is green (it read `yo verify --strict ./src`; the flag is deleted, [`DEFAULT_ON_VERIFICATION`](../backlog/DEFAULT_ON_VERIFICATION.md) D13): the compiler is verified free of runtime errors and meets every stated contract, except the N functions at the FFI boundary, listed here." | the mutable-heap model, globals, invariant inference at scale over evaluator + codegen (156k LOC) |
| **M5** | "These passes are proved correct: …" | functional contracts on chosen passes (dup/drop balance, side-table re-keying, path canonicalization) |

What no milestone claims: **semantic preservation** (the emitted C means
what the Yo source means). That is CompCert's theorem, it needs a formal
semantics of Yo and of C11 in a proof assistant, and it is not a rung of
this ladder. "Verified" on this ladder means what
it means for Dafny, SPARK and Prusti programs: no runtime errors on any
input, and every stated contract holds. Say exactly that.

*Checked 2026-12-19:* a proof assistant is one way to pay for that semantics, not the
only split. Rattle formalizes its IR and the machine and trusts its front end, "Because
the surface language does not currently have defined semantics" (`README.md:38`); its
proofs end at a machine model whose match with the real one is "tested, not proved"
(`README.md:74`). [`PROVEN_CORE.md`](../backlog/PROVEN_CORE.md) takes that split for Yo: the
compiler's output is checked against a proved core. The precedent and its price:
[`RATTLE_ADOPTION_CANDIDATES.md`](../backlog/RATTLE_ADOPTION_CANDIDATES.md) §8.

**Amended 2026-11-13:** semantic preservation is no longer a non-goal of
the project. It is the goal of a separate plan,
[`PROVEN_CORE.md`](../backlog/PROVEN_CORE.md), which reaches it by a checked core and
never by annotating `src/`. Nothing on this ladder changes: its sentences,
its gates and its Z3-only proof path stand as written.

One rule governs every number that ever appears in those sentences:
**re-derived, never copied.** A claim sentence that cites a count ("the N
functions at the FFI boundary", "M of K functions proved") cites numbers
the sweep re-derives from `outcomes.tsv`. The mechanism, so it is a gate
and not a habit:

- **Marked numbers.** A published sentence wraps each count in a claim
  marker naming the artifact row it comes from
  (`<!-- claim:ok_with_obligations module=src/types/utils.yo -->2<!-- /claim -->`);
  the sweep's `--claim-check` mode re-renders every marked number from
  the current run and fails CI on any difference. A number that carries
  no marker is not a claim and may not appear in a claim sentence (the
  check also fails on an unmarked integer inside a marked sentence).
- **Scope: `README.md` and `docs/`.** Plans carry dated measurements
  ("measured 2026-09-18") and are history, not claims; they are exempt.
- **Scope and date in the sentence.** Every claim sentence names what was
  swept (which modules, which mode) and the run date, so a number can
  never be read as wider than its sweep.
- **Never a denylist.** The check diffs against the generated artifact,
  never against a list of retired values: a list catches only the stale
  numbers someone remembered to add.
- **Paths too.** An artifact a claim sentence cites (a script, a
  baseline file, a report) must exist in the tree; a missing one fails
  closed, exactly like `scripts/check-issue-refs.sh` for `issues/` paths.
- **Phrases are licensed by rungs.** "The compiler is verified" and its
  kin are allowed in a published sentence only once the ladder rung that
  licenses them is green; the check carries the phrase→rung table.
- **Detector recall before ratchet.** Before any detector's number
  (vacuity flags, `assumed()` sites, mutation kills) enters a ratchet or
  a claim sentence, a hand-audited sample of its hits AND its misses is
  recorded in the landing PR. A ratchet protects whatever number it was
  given, including an undercount.

Until a sentence ships, the ratchet is the guard.

Precedents, so the claim is calibrated (re-checked 2026-10-26 against the
`dafny-lang/dafny` tree): no SMT-contract language has verified its own
compiler. Dafny's compiler — including every target backend (C#, Go, …)
— is C#; the one Dafny-written compiler component is the Dafny→Dafny
backend's AST and pretty-printer
(`Source/DafnyCore/Backends/Dafny/*.dfy`), and the verification core
(resolver, Boogie translation, Boogie, Z3) is unverified C#/C++. SPARK's
compiler is not in SPARK; CompCert and CakeML are verified compilers,
but in Coq and HOL4, not in themselves. M4 would be a first of its kind
(*corrected 2026-12-19:* the first for an SMT-checked one; Rattle's
compiler is written in Rattle and its crates are proved in a proof
assistant, the front end free of undefined behavior and the backend to a
refinement theorem —
[`RATTLE_ADOPTION_CANDIDATES.md`](../backlog/RATTLE_ADOPTION_CANDIDATES.md) §8);
M1–M3 are each already a stronger statement than any competitor makes
about its toolchain.

*Checked again 2026-12-14:* one more component is in Dafny than the paragraph
says. The Rust backend is written in Dafny, `Source/DafnyCore/Backends/Rust/*.dfy`,
chiefly `Dafny-compiler-rust.dfy` (189,672 bytes at tree `2914c3b221a0`), with
`Dafny-compiler-rust-proofs.dfy` beside it: "These modules do not contain any
compiled code because they only proves properties about DCOMP". The claim
stands: those proofs are lemmas about the backend's identifier escaping (that
it is invertible), and the resolver, the Boogie translation and Z3 are not verified
([`DAFNY_ADOPTION_CANDIDATES.md`](../backlog/DAFNY_ADOPTION_CANDIDATES.md) §8).

*Checked again 2026-12-19:* one compiler is written in its own contracted language and
proved, and it is not SMT-checked. Of Rattle's, "Each crate of `compiler/` has contracts
and a theorem, like any library, except for `pruning_selected`, `listing`, many tests and
their harness" (`rattle/docs/THREAT_MODEL_DETAILS.md:46`). What is proved differs by part.
The backend's source meets a refinement theorem from its IR to x86-64 bytes. "The front
end, the prover and the command line are proved to have no undefined behavior", and none
of their contracts "relates source to MIR, or a contract to its statement" (`:50`). The
`rattle` binary that ships is made by no verdict (`:49`, `:52`). The front end's claim is
the class of claim M4 makes, reached in a proof assistant
([`RATTLE_ADOPTION_CANDIDATES.md`](../backlog/RATTLE_ADOPTION_CANDIDATES.md) §8).

## Baseline — measured 2026-09-18 (pre-VBD), re-derived at V5 Generation B

The 2026-09-18 run (`yo verify ./src --format json --std-path ./std`,
tree `4ef01a66a`, `yo 0.2.36`, Z3 5.1.0, Apple M-series) measured the
pre-VBD tree: 4,049 verify targets, 57 `ok` (1.4%) of which **2
discharged an obligation** and 50 were vacuous (the vacuity gate's
origin, below), 3,992 `outside-subset`, none refuted, 199 s wall. The
two report defects the sweep found are fixed and in
`issues/fixed/verify-report-fn-id-carries-file-scheme-absolute-path.md`
and
`issues/fixed/verify-ok-with-zero-obligations-is-indistinguishable-from-a-proof.md`.
The per-blocker breakdown and the tree-vs-seed re-measurement are in
git history at this section's pre-2026-10-26 revision; the ratchet's
baseline re-records when V5 Generation B finishes re-spelling `src/`.
What survives VBD unchanged is the constraint that shaped the campaign:

### Verifying the compiler is memory-bound — measured 2026-09-18 (M0)

| scope | peak RSS | wall |
| --- | --- | --- |
| whole tree (`./src`) | **9.33 GB** | 195 s |
| `./src/verifier` | 8.18 GB | 50 s |
| `./src/types` | 6.72 GB | 37 s |
| front end (5 modules, chunked) | **1.88 GB** | 23 s |
| one module (`./src/lexer.yo`) | 1.58 GB | 5 s |

This is a campaign-shaping constraint, found the hard way: M0's first CI run
of the whole-tree sweep died at 11 minutes with `exit code 143` and *"The
runner has received a shutdown signal"* — a hosted runner cannot hold 9.3 GB.

**Chunking is not a cure by itself.** A chunk pays for its whole import
closure, so `src/verifier` alone is still 8.2 GB; only the front end, whose
closure is small, is cheap. So:

- **CI sweeps the modules being annotated** (today the front end, M2's target),
  and the scope widens as the campaign climbs. The ratchet compares only
  modules the sweep actually covered, so narrowing the scope can never fake a
  regression, and `--record` merges rather than truncating.
- **The whole-tree number is taken deliberately** — locally or on a big
  machine — with `scripts/verify-src-sweep.sh` (no `--path`).
- **Lever L8 (incremental `yo verify`) is re-ranked.** It was filed as a speed
  lever for M3; it is really what makes verifying the whole compiler possible
  in CI at all. The per-function skip must avoid holding every function's
  state at once, not merely avoid re-solving.
- Open question 1 (`verify` vs `verify+` for `src/`) now has a second axis:
  whichever mode `src/` adopts, `yo check ./src` must not pay 9.3 GB.

## What the compiler needs from the verifier — the census

`scripts/verify_src_census.py` (M0), over the 3,799 pre-VBD `fn(...)`
signatures in `src/` — a function counts once per kind it needs; 19.4%
needed none. The 2026-10-26 rewrite states the categories
in post-VBD terms; the percentage shares are the 2026-09-18 pre-VBD
measurement, re-derived at V5 Generation B when `src/` finishes spelling
its explicit clones (`VALUES_BY_DEFAULT.md` V2c/V5; the B4 sweep):

| Share | Signatures that take | Verifier work it implies |
| --- | --- | --- |
| 43.5% | `str` / `String` | strings as first-class subset values (Seq of bytes) — lever L1. Unchanged by VBD: buffers are still heap storage |
| 43.8% | `AstExpr` / `ExprInfo` / `TypeValue` / `EvalValue` — post-V5 explicit-clone `Rc` trees | **datatypes, with the immutability guaranteed by TYPE** (decision 46: `Rc` is read-only through every handle) — lever L3, whose syntactic discipline check is deleted |
| 20.1% | `ArrayList` / `HashMap` / `HashSet` — post-V2b VALUES over raw buffers | collections through their std contracts — lever L4, whose aliasing exclusion becomes unrepresentable in owned code (decision 42) |
| 14.0% | `EvalContext` / `Environment` (mutated in place at 646 pre-VBD sites) | the mutable-place model — lever L6. Whether each shape lands as `&mut` paths (in the subset through the alias model) or behind `RefCell` (outside it) is decided by the post-V5 census |
| 13.7% | `Exception` (1,413 `exn.throw` sites) | none after E-4 of [`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md): the parameter is deleted and the failure is a `Result`, an ordinary datatype. Lever L2 is withdrawn |
| 4.6% | `Io` | not verified, by design (effects are the frame rule) |
| 2.9% / 0.6% | `&T`/`&mut T` params / closures | `&T`/`&mut T` are IN the subset as root-alias places (decision 43's verifier rule); closures stay out |

Other sizes that shape the plan (pre-VBD counts, re-derived at V5):
**3,382 `while` loops** (each needs an invariant in `verify` mode), **285
module-level registries** — of which only the `mut(...)`-marked ones are
writable after decision 47 (an unmarked global is never written after its
initializer, and the verifier carries no frame condition for it at all),
and **108 `unsafe(...)` sites** (the `assumed()` boundary).

The pre-VBD census's key finding survives as a type invariant. It found
**only 2 in-place writes through a `ref(enum)`** in the whole tree — the
AST, the type values and the evaluated values are built and then read —
and concluded they are **algebraic datatypes, not heap objects**: no heap
model, no framing, just `declare-datatypes`, which the encoder already
emits for structs and enums. Post-VBD that conclusion is no longer a
measurement but the type system's guarantee (decision 21's trees stay
`Rc` and `Rc` is read-only, decision 46); the two pre-VBD writes are
explicit shapes now — the `Variable` cell update is L6's subject, and
the `verify+`-strip rewrite stays outside verified code. The genuinely
mutable state is confined to
the evaluator's context and environments, the `mut`-marked registries,
and `RefCell` cells, and each has a cheaper answer than a general heap
model (L4–L6 below). LOC by area, for sizing the milestones:

| Area | LOC | fn signatures |
| --- | --- | --- |
| front end (`lexer`, `token`, `parser`, `expr`, `formatter`) | 7,624 | 96 |
| `src/verifier/` | 6,736 | 142 |
| `src/types/` | 9,808 | 285 |
| `src/evaluator/` | 98,397 | 766 |
| `src/codegen/` | 58,302 | 575 |
| `src/lsp/`, `src/doc/` | 13,774 | 188 |

## Foundations: do we have to stick to SMT contracts?

The maintainer asked whether the SMT-contract approach is the only route
and whether matching logic is related. The answer, per alternative:

| Foundation | What it would give self-verification | Verdict for this campaign |
| --- | --- | --- |
| **SMT contracts** (Dafny, SPARK, Prusti/Verus, Why3) — the current verifier | Automation: the solver does the per-iteration and per-branch reasoning; no proofs written | **Keep as the backend.** Its two known weaknesses are exactly the two campaign risks: annotation burden (3,382 loops) and framing (mutable refs). Both have known mitigations *inside* the SMT tradition — L6 and L7 below |
| **Dependent types / proof assistant** (Bend 2, Lean, Rocq, F*) | Full expressivity; CompCert/CakeML prove semantic preservation this way | Rejected for Yo (`reference/DEPENDENT_TYPES_POSITION.md`); the Bend comparison shows the cost (hand-written inductions). Would also *not* make M4 cheaper: every loop still needs its invariant, now proved by hand (*sharpened 2026-12-19:* in Rattle the invariant is stated by hand; a tactic runs on its goals only where the proof files ask for one and closes the easy ones; the lemmas and the other answers are by hand, at 3 to 16 lines of specification and proof per line of code in its libraries — [`RATTLE_ADOPTION_CANDIDATES.md`](../backlog/RATTLE_ADOPTION_CANDIDATES.md) §8, §13) |
| **Matching logic / K** | Define Yo's semantics once in K, get a symbolic executor and a reachability-logic prover | Assessed and declined 2026-09-09 (`reference/MATCHING_LOGIC_RESEARCH.md` §6 Option A): no solver decides it, every discharge funnels back through FOL/SMT-LIB, and its selling point ("semantics once") solves a problem Yo does not have — the evaluator *is* Yo's executable semantics. **Related, not alternative**: its §7 borrowings (proofs about the program that runs, flat-heap capture of separation logic) are the design input for L6. Its §8 parked idea — a K semantics of Yo as an *external audit oracle* — is the one thing that could ever check the M4 claim from outside, and it stays parked at research-collaboration cost |
| **Abstract interpretation** (Astrée, Frama-C EVA, Infer) | Absence of runtime errors on unannotated code, whole-program, no invariants written | **Adopt as a lever, not a foundation** (L7): an interval/octagon pass generates candidate loop invariants that the SMT verifier then *proves*, so the claim stays "verified", not "analyzed". This is how the 3,382 loops get done; it is the industry answer to AoRTE at scale |
| **Translation validation** (Alive2 for LLVM; per-compilation equivalence checks) | Check each compilation's output instead of the compiler | Out of scope: needs C11 semantics and an equivalence checker; D2 dropped external model checkers. Differential testing (CTFE vs compiled output over the corpus) already plays the pragmatic version of this role |
| **Ownership-based framing** (Prusti/Viper permissions from Rust ownership) | Framing for mutable heap without separation-logic annotations | **Settled by VBD, not chosen here** (2026-10-26): decisions 42/43 give permission-style framing from origins — a `&mut(T, p)` parameter names exactly the place set the callee may touch, and the alias model VBD's B14 builds havocs precisely it. L6 keeps only the singleton-vs-flat-heap question underneath |
| **Proof certificates** (Z3 proof logs + a small checker) | Remove Z3 from the trusted base | Parked (`MATCHING_LOGIC_RESEARCH.md` §8); relevant to M3's "the verifier is verified" sentence — the checker would be the thing to verify in Yo. V8+ at the earliest. The design rules to apply when it is un-parked (what the certificate binds to, checker versioning, the check/verify split, fail-closed) are recorded with the parked route in `archive/THEOREM_PROVING_NEXT.md` §8 |

So: the backend stays SMT; the *front* grows two things the current
verifier plan does not have — invariant inference and a mutable-heap
model — and takes the datatype view of immutable references. None of that
changes decisions D1–D12 of `FORMAL_VERIFICATION.md`.

## Trust: who verifies the verifier

The verifier is part of the compiler, so "the compiler verifies itself" has
the shape of self-hosting: a binary vouching for its own source. The
bootstrap answer applies unchanged. The **seed release** verifies the tree;
the **tree-built binary** verifies the tree; the two verdict reports must
be byte-identical after path normalization — a *verification fixpoint*
next to the emission fixpoint (`scripts/bootstrap/fixpoint_only.sh`). Z3
is pinned and budgets are `rlimit`-deterministic, so a mismatch is a
compiler difference, never solver noise. Uncovered: a bug shared by seed
and tree, and the encoding itself (mitigated by the bugged-twin
discipline: every positive fixture has a deliberately broken sibling that
must refute, and M3's consistency laws check the encoding against CTFE).

The third leg is a **mutation gate over `src/verifier/` itself**
([`backlog/FORMAL_VERIFICATION.md`](../backlog/FORMAL_VERIFICATION.md)
"Mutation testing the verifier"): the corpus that catches
deliberately-bugged user programs must also catch a deliberately bugged
verifier — flip an encoding operator or a verdict mapping, rebuild, and
the tests must go RED. A surviving mutant is a hole in the twin corpus.
The gate runs PR-scoped (a PR touching `src/verifier/` mutates the
functions it changes), its committed score is a regenerated artifact
under the re-derived-numbers rule, and it is the systematic answer to
"the twins only cover the bugs someone already thought of".

The fourth leg is the cheapest: a **distrust lane**. A retained assert is
a test oracle, not only a recovery mode. CI compiles `tests/spec` and the
contracted std under `--verify-mode paranoid`
([`backlog/FORMAL_VERIFICATION.md`](../backlog/FORMAL_VERIFICATION.md)
"Verification modes": prove everything, erase nothing) and runs them; an
assert that fires at a site whose obligation the same run recorded as
Proved is a verifier soundness bug by construction, and the obligation id
in the assert message makes the join free. The mutation gate asks whether
the corpus can see a broken verifier; the distrust lane asks whether the
unbroken verifier ever proved something false on an input that actually
ran. Neither leg is a required check until it has been green for a week,
the rule `verify-src` followed.

## The vacuity gate — contracts that prove nothing

M0 measured the failure mode on Yo's own tree: **50 of 57 `ok` outcomes
were vacuous** — zero obligations discharged. The ratchet already counts
only `ok`-with-obligations, which keeps those functions out of the climb.
But two vacuity shapes are invisible to that screen, and both get
*likelier* the less hand-written the contracts are:

1. **Vacuous hypotheses.** A `requires` set no input can satisfy (one
   impossible clause, or two that contradict) makes every `ensures` of
   the function trivially provable. The function is dead by contract; its
   proofs say nothing. The zero-obligation screen cannot see this — the
   obligations exist, and they all discharge. A *called* function with
   contradictory `requires` already surfaces as refuted caller
   obligations; the silent case is the function nobody calls yet.
2. **Vacuous conclusions.** An `ensures` (or `assert`) predicate that
   holds with the hypotheses dropped guarantees nothing — it documents
   rather than bounds. Mixed into an otherwise real contract, it inflates
   the clause count without adding proof content.

Both are the natural output of an author working against a ratchet —
which is exactly what M4 is (an agent loop annotating 1,341 signatures
against `--strict`). The gate:

- **The queries** ([`backlog/FORMAL_VERIFICATION.md`](../backlog/FORMAL_VERIFICATION.md)
  "Vacuity checking", planned): per verified function, one
  hypothesis-consistency query over the function's **entry premise
  set** — `requires`, parameter refinements, the callee facts the
  verifier injects, the pre-state frame — never a per-path condition (a
  contradictory path is unreachable code, a different diagnostic); and
  per `ensures`/`assert` clause two conclusion probes: with every premise
  dropped (a tautology) and with the body dropped but the entry premises
  kept (the clause follows from `requires` alone, so the code never
  mattered — the model-checking analogue, and the shape a loop produces:
  `requires(x >= 0)` … `ensures(r >= 0)` with `r` never constrained by
  the body). Same rlimit/seed/cache discipline; proof verdicts never
  change.
- **Severity.** A hypothesis-vacuous function is a `--strict` failure, a
  fourth class beside `assumed`/`outside-subset`/`unproven`: it is never
  intentional, every proof in it is void, and a function dead by
  contract passing a strict gate is exactly the lie the gate exists to
  stop. A vacuous conclusion is a warning whose hint says "delete this
  clause" (an author optimizing for a count has no reason to keep it);
  it is sound, so it does not fail the gate. *Amended 2026-12-08
  (DEFAULT_ON_VERIFICATION D11, §2.4):* the body-dropped probe lands as
  that plan's S2b; a `trivial` clause stays a warning in every mode and
  `--strict` denies it, as it denies `outside-subset`, another coverage
  hole. No count ratchet on `std` before S3. *Amended 2026-12-09
  (DEFAULT_ON_VERIFICATION D11a):* a `trivial` clause does not count as a
  spec, and it becomes an error by default at that plan's S6c (v0.3.1).
- **The ratchet**: the sweep records, per module, hypothesis-vacuous
  functions and vacuous-conclusion clauses alongside
  ok-with-obligations; both may only fall. A rise fails CI exactly like
  an ok-count drop.
- **The counting rule**: a function counts toward the M0/M4 ratchet when
  it has ≥1 discharged obligation AND no hypothesis-vacuity flag. A
  tautological clause among real ones does not zero the function — it is
  flagged and ratcheted separately.
- **The interim gate**: until the queries land, the zero-obligation
  screen is the gate (it caught M0's 50). The queries add hypothesis
  contradiction, which no output-screening can see.
- **Recall first.** The first run's flags, and a sample of the unflagged
  functions, are hand-audited before the counts enter the ratchet (the
  re-derived-numbers rule above).

Three companion honesty artifacts stand behind every `assumed()`:

- **The `assumed()` inventory** — per module, the fn and clause of every
  `assumed()` site, generated from the verifier's report (the outcome
  data the evaluator already records), never from a text search of the
  source: a search counts what the source spells, the report what the
  proofs rest on. The FFI-boundary list in M4's sentence is this
  artifact, never hand-maintained in a doc.
- **A rationale per site.** `assumed()` takes no argument today (the
  evaluator rejects one). It grows a required string —
  `assumed("raw-buffer body; the contract is exercised by the L3
  corpus")` — that the inventory publishes beside the site, so an agent
  reaching for `assumed()` to go green has to write down why, and a
  reader of the inventory sees the reasons without opening the tree.
  Seed gate: Generation A teaches the evaluator to accept and record the
  string; Generation B requires it once `SEED_VERSION` carries A
  (`backlog/SEED_VERSION_AUTOMATION.md`).
- **Trust pins.** A committed `scripts/bootstrap/verify-trust-pins.tsv`
  lists, per ladder sentence, the `assumed()` clauses the sentence's
  proofs transitively rest on (from the unsat cores,
  `backlog/LEAN_ADOPTION_CANDIDATES.md` LE2). Growth fails CI; a pin the
  proofs no longer need fails as stale. The inventory says what the tree
  declares; the pins say what each published sentence depends on, and
  only `--record` with the diff in the PR moves them.

A final, softer rule for M4: when a refutation shows that a *desirable
property is false* rather than the code being wrong, the negative fixture
stays in the corpus as the recorded boundary — the checked statement that
the tempting claim is false — instead of dying with the issue that filed
it.

### Order and cost — the honesty items

Each is verifier, sweep or CI work, not subset growth, so none is a
lever; each lands with the re-derived-numbers rule applied to its own
output.

| Item | Depends on | Size | Where it lands |
| --- | --- | --- | --- |
| `--verify-mode paranoid` (prove everything, erase nothing; the one CLI override that beats a module's `Pragma.Verify`) | nothing | XS: one branch in `resolve_verify_mode`, the assert-strip pass skipped | `src/evaluator/builtins/contracts.yo`, FV "Verification modes" |
| Distrust lane | `paranoid` | S: a CI job building and running `tests/spec` + std under `paranoid`, an assert-site → obligation-id join | `.github/workflows/test.yml`, FV test strategy |
| Vacuity probes + the `--strict` class + the sweep columns | nothing | ~1 week | `src/verifier/`, the JSON report, `scripts/verify_sweep_report.py`, the baseline |
| `assumed(reason)` | nothing (Generation A); `SEED_VERSION` carrying A (Generation B) | XS + XS | `src/evaluator/builtins/contracts.yo`, std's `assumed()` sites |
| `assumed()` inventory | the report's per-fn outcome data (exists) | days | `scripts/verify_sweep_report.py` |
| Trust pins | the inventory; unsat-core rendering (LE2 / K L4) | days | `scripts/bootstrap/verify-trust-pins.tsv` |
| `--claim-check` | `outcomes.tsv`; the first published sentence | days | `scripts/verify-src-sweep.sh`, CI |
| Mutation gate (diff lane) | nothing — the in-process oracle exists (`tests/internal/verifier_*.test.yo`) | 1–2 weeks | `scripts/`, FV "Mutation testing the verifier" |
| `yo verify --blame <prev-report>` | K L1 stable obligation ids | days | FV "CLI & pipeline integration" |

## The levers — verifier work the campaign needs

Each lever is a slice of `FORMAL_VERIFICATION.md`'s deferred subset growth,
ordered by the census. Every lever ships with the S0 sweep re-run and the
new `ok`-with-obligations count in its PR description.

- **L1 Strings.** `str`/`String` as subset parameter and local types,
  encoded as `Seq (_ BitVec 8)`; `len()`, byte indexing, `==`, `+` as
  `seq.len` / `seq.nth` / `=` / `seq.++`; string literals as byte
  sequences. `str_bytes` (V5) becomes the identity view. UTF-8 validity
  stays axiomatized (FV Open Question 3). Unlocks 43% of signatures.
  **Landed in v0.2.88, with one change of encoding:** a string is the list
  model's byte pair `ByteStr_mk (contents : Array BV64 BV8) (len : BV64)`
  (`src/verifier/vc.yo`), not `Seq (_ BitVec 8)`. With the length read as
  `int2bv` of `seq.len` (or as a `bv2nat`-tied constant),
  `(a + b).len() == a.len() + b.len()` is `unknown` at 5,000,000; the pair
  proves it, as R2 task 2 found for lists. Modeled: literals (decoded bytes),
  `len`, `is_empty`, `byte_at(i)`, `s(i)` and `s.as_bytes()(i)` under
  `index-in-bounds`, `==`/`!=` (extensional), `+`, and `as_str`, `clone`,
  `String.from(s)`, `&s.*`; any other method is a callee, and the ordering
  operators are outside the subset. `str_bytes` stays the literal-only ghost
  `Seq`. Measured on the front end (`scripts/verify-src-sweep.sh` over the
  five modules, the stage-1 binaries before and after, 2026-12-12): of 304
  functions, the parameter gate blocks 251 (was 291), 13 are `ok` (was 3, all
  without obligations: comparisons against literals), and none yet discharges
  an obligation. The next blockers there are calls to uncontracted callees
  (a template string's formatting, `push_str`, the other `String` methods:
  30 functions) and `while` loops without an invariant (4); contracts on the
  std string methods are what L1 leaves to L4.
- **L2 Exceptions as exit paths — WITHDRAWN 2026-11-28** (VERDICTS-96): `ctl`
  and `unwind` are deleted and errors become values ([`ERRORS_AS_VALUES`](../reference/ERRORS_AS_VALUES.md)); E-4
  removes the `Exception` parameter from `src/`, and E-1v makes an early
  `return` (what `try` produces) an exit path. The lever as it was written:
  `exn.throw(e)` is an abnormal exit:
  like `panic`, no `ensures` obligation on that path, but *recoverable*, so
  a call to a throwing callee splits into a normal path (assume `ensures`)
  and a throwing path (nothing assumed, control leaves the caller unless a
  handler is in the verified body — handlers stay outside the subset
  initially). An `Exception` parameter is accepted as an opaque token.
  Optional later: `throws(P)` exceptional postconditions.
- **L3 Trees as datatypes.** Decision 21's trees stay `Rc` post-V5, and
  an `Rc` payload is read-only through every handle (decision 46), so
  the pre-VBD syntactic discipline check — "the verified body never
  writes through" — is deleted: the immutability is a type guarantee. A
  tree value is encoded as its value datatype (`declare-datatypes`); an
  explicit `Rc.clone` is a share of an immutable value, which the
  encoding never needs to track. A `RefCell`-reaching value is the
  subset error, per decision 46's narrowed exclusion (a verifier-side
  `Rc` parameter was already outside; only `RefCell`-reaching ones stay
  out now). Unlocks ~47% of signatures at once (pre-VBD share;
  re-derived at V5).
- **L4 Collections through their contracts.** Post-V2b a container is a
  VALUE over a raw buffer whose core ops already carry contracts and
  `assumed()` (V6 task 5). The verifier models an `ArrayList(T)` value
  as `(Seq T)` (and `HashMap(K, V)` as `(Array K (Option V))`,
  `HashSet(T)` as `(Array T Bool)`) and reads each std op's `ensures` as
  the transition on that model — no body opened. The pre-VBD aliasing
  exclusion (two refs to one list, policed syntactically) is
  unrepresentable in owned code (decision 42: a copy is a new value);
  mutation of a lent container goes through `&mut` and the alias model.
  A container stored inside a `RefCell` payload is a subset error until
  L6.
- **L5 Globals as implicit state.** A module-level `::` comptime constant
  folds. A `mut(...)`-marked registry is an implicit `&mut` parameter of
  every function that writes it (the effect analysis in
  `src/evaluator/effects/` already knows which functions touch which
  globals): entry value havoc'd, writes tracked two-state, `old(g)`
  legal. An UNMARKED global is never written after its initializer
  (decision 47) — the verifier carries no frame condition for it, which
  is most of the pre-VBD 285.
- **L6 The mutable-place model** — `EvalContext`, `Environment`,
  `Variable` cells and any collection stored inside a cell. VBD settled
  the shape above the heap question: decision 43's verifier rule models
  a `&T` parameter as a lent, unchanged place, a `&mut T` parameter as a
  modifiable one, and a bound reference as an alias of its root — so the
  singleton treatment (a type with one live instance per verified call,
  such as `EvalContext`, is an implicit parameter like a global) IS the
  alias model VBD's B14 step builds, and this lever extends it from
  parameters to the two context objects. Burstall-Bornat flat heaps (one
  SMT array per (type, field), references as an uninterpreted sort)
  remain the fallback, on D2's trigger re-anchored post-V5 (M4's exit
  gate). FV Open Question 1 is decided here, for the compiler's shapes.
- **L7 Invariant inference.** An interval + zone (difference-bound)
  abstract interpretation over the verified body proposes candidate
  invariants per loop (bounds on the loop counter, `len` relations,
  monotone indices; D3); Houdini-style
  elimination keeps the inductive subset; the SMT verifier proves the
  result as if the user had written it, and `--explain` shows the inferred
  clauses. The user-written `invariant(...)` stays authoritative when
  present. Without L7, M4 is 3,382 hand-written invariants; with it, the
  hand-written ones are the interesting few.
  *Noted, not adopted* ([`VERDICTS-120`](../verdicts/VERDICTS-120-keep-for.md)):
  a `yo fix` migration of `src/`'s index-`while` loops whose index is used
  only as `xs(i)` into `for(&xs, …)`. It removes an invariant and an
  index-in-bounds obligation per loop, as an alternative to L7's inference;
  a candidate, with [`VERIFIED_FOR_LOOPS`](../backlog/VERIFIED_FOR_LOOPS.md) as the
  verifier side.
- **L8 Incremental `yo verify`** (re-ranked by M0's memory measurement above:
  this is a feasibility lever, not only a speed one). The cache is per query;
  add a per-function skip keyed on the function's source hash + callee contract set +
  solver pin (the `INCREMENTAL_COMPILATION_ZIG_LESSONS.md` per-definition
  hash), so `yo check ./src` under `Pragma.Verify` pays only for edited
  functions. Needed before any `src/` module opts in by default. Built when
  PROVED_BY_DEFAULT's gate PD4a fails (2026-12-11).
- **L9 Laws and lemmas** (B1/B2 of the Bend plan): the M1/M3 consistency
  proofs between CTFE and the encoding are `law`s over recursive spec
  functions.

## Milestones

Each milestone is several PRs; each PR states which lever or module it
lands and the sweep numbers before/after. Seed gate: contracts, pragmas
and invariants are old syntax (Phase 0), so annotating `src/` needs no
generation split; only `law` (B1) does.

### M0 — Measure, fix the report, ratchet (1–2 weeks)

> **Status: LANDED (verified in-tree 2026-10-18; all four tasks).** The
> sweep, census and ratchet are in the tree (`scripts/verify-src-sweep.sh`,
> `scripts/verify_src_census.py`,
> `scripts/bootstrap/verify-src-baseline.tsv`) and CI runs them as the
> `verify-src` job (in `merge-gate`'s `needs`, so required); both report issues are in `issues/fixed/`
> (`verify-report-fn-id-carries-file-scheme-absolute-path.md`,
> `verify-ok-with-zero-obligations-is-indistinguishable-from-a-proof.md`).
> The baseline holds one module (`src/types/utils.yo`, 2 functions);
> M1 is next. The campaign's prerequisites also landed since the
> drafting: B0 `--strict`, B1 `law`, B2 lemmas (#1075/#1106/#1107), so
> L9 and every `--strict` exit criterion are unblocked. The baseline's
> counts are pre-VBD; `--record` re-records them at V5 Generation B.

1. `scripts/verify-src-sweep.sh`: runs the whole-tree sweep, writes
   `outcomes.tsv` (fn, outcome, blocker, obligations), prints the outcome
   and blocker tables; `scripts/verify_src_census.py` produces the
   signature census above. Both deterministic (sorted by canonical id).
2. Fix the two report issues (canonical fn ids; `ok (no obligations)` +
   `vacuous : true`).
3. Ratchet file `scripts/bootstrap/verify-src-baseline.tsv`: per module,
   the `ok`-with-obligations count; the sweep fails on a drop or on any
   `refuted`; a rise prints the new numbers to re-record deliberately.
4. CI job `verify-src` (not required until green for a week) runs the
   sweep and uploads `outcomes.tsv`; the README badge-level sentence is
   M0's claim.

**Exit:** sweep + ratchet in CI; both issues in `issues/fixed/`.

### M1 — The semantic kernel (4–6 weeks)

1. Comptime integer arithmetic (`src/evaluator/builtins/comptime_numeric_fns.yo`;
   D4): first the refactor that hands the pure carrier helpers
   `(bits : u8, signed : bool)` instead of a `TypeValue`, then `ensures`
   stating the bitvector result per op for every width and signedness
   (`apply_bounds` = the wrap, division/modulo/shift by signedness,
   `check_int_overflow`, `bit_not_int`, the `parse_i64`/`parse_raw_int`
   family, narrowing and widening casts); module under `Pragma.Verify`;
   zero `assumed()`. A refutation here is a silent
   miscompile of a constant expression — file it as an issue with the
   counter-example.
2. Struct layout (`src/target.yo` + codegen size/align/offset helpers):
   alignment divisibility, monotone aligned offsets, the per-target empty
   aggregate rule (MSVC 4 bytes, GNU 0) as explicit `ensures`.
3. The verifier's own tables (`src/verifier/encode.yo`): sort widths per
   type and target, `_measure_is_signed`, mangling determinism.
4. Verification fixpoint: `scripts/bootstrap/verify_fixpoint.sh` — the
   S0 sweep under the seed-built and tree-built binaries with
   `--no-cache`; `outcomes.tsv` byte-identical. Non-required CI step
   first.
5. Docs: `docs/{en-US,zh-CN}/SELF_VERIFICATION.md` stating M1's claim and
   exactly what it covers — carrying only numbers the sweep re-derives
   (the rule above).
6. **Pinned known-answer rows** for tasks 1–3: comptime examples
   asserting exact results for representative (value, width, signedness)
   tuples — wrap at the boundaries, division and modulo rounding per
   signedness, shift edges, narrowing truncation, widening
   sign-extension. The `ensures` families state the general property for
   all inputs; the pinned rows make any drift between the comptime
   implementation and a later change a failing test the day it happens,
   on the boundary inputs the width/signedness table enumerates (min,
   max, −1, 0, 1, the half-way points, every shift distance at the
   width). The census lists each `ensures` family with its pinned rows;
   a family without one is reported.

**Exit:** the three modules verify with zero `assumed()`; the fixpoint
step is green; the pinned known-answer rows run in CI; M1's sentence is
true and documented.

### M2 — The front end (one quarter)

Levers **L1, L3, L4** (in that order — each re-measured; L2 is withdrawn, its
share served by ERRORS_AS_VALUES E-4 and E-1v), then annotate
`src/lexer.yo`, `token.yo`, `parser.yo`, `expr.yo`, `formatter.yo` under
`Pragma.Verify` with hand-written invariants (96 functions; count the
loops when starting — this is also the calibration for L7's value). Fix
what refutes; every refutation is an `issues/` entry. `assumed()` only at
`unsafe(...)` sites, each listed in the docs.

**Exit:** `yo verify --strict` (B0) green over the five modules; M2's
sentence documented with the `assumed()` list.

### M3 — The verifier and the type layer (one quarter)

Levers **L5, L8, L9**; annotate `src/verifier/` and `src/types/` (427
signatures). **Prerequisite (2026-10-26): VBD B14's verifier alias-model
step lands first** — annotating `src/verifier/` against the pre-VBD
alias machinery would be work re-done, and the subset rules the module is
annotated under are decision 43's (`&T` a lent unchanged place, `&mut T`
a modifiable one, references modelled as aliases of their roots). The
consistency laws: for each comptime integer op, a `law`
stating that CTFE's result equals the encoder's bitvector term applied to
the same operands (M1 proved each side against the model; M3 states the
equality between the two implementations directly). Each law pairs with a
**pinned twin**: concrete operands for which a test asserts that the
compiled CTFE path AND the encoded SMT model (evaluated through the
existing encode-golden harness) both equal the pinned constant. The law
is the for-all-inputs theorem; the twin is the divergence tripwire that
fails the day the two implementations drift; a `law` with no twin is
reported by the census. `yo verify` becomes
incremental (L8) before `src/verifier/` opts in, so `yo check ./src` stays
usable.

**Exit:** `yo verify --strict src/verifier src/types` green; the
consistency laws in CI; `yo check ./src` wall time within 2× of today's.

### M4 — Evaluator and codegen (two to four quarters)

Levers **L6, L7**; then the long tail: 1,341 signatures, most of the 3,382
loops and the 646 context writes (all three pre-VBD sizing; the post-V5
census re-derives them). The annotation work is done the way the
language is designed to be written — by an agent loop against
`yo verify --strict` with `--explain` and the counter-examples, module by
module, with the sweep's ratchet as the progress meter and the vacuity
gate as the honesty meter (a module's contracts count only when
non-vacuous). Three rules keep the loop's own score honest: a re-check
runs with a fresh verify cache; a helper lemma or `assumed()` the loop
adds counts only if the module was red without it (the base-still-open
check); and the loop reads diagnostics, `--explain` and counter-examples,
never raw SMT-LIB. Expect the
verifier to find real bugs in the evaluator and codegen (the std
dogfooding did); each is an issue + regression test.

**Exit:** `yo verify --strict ./src` green; the `assumed()` list is
exactly the FFI / raw-pointer boundary and is published (generated by the
sweep's `assumed()` inventory); the vacuity gate's per-module numbers are
at zero or falling; M4's sentence
goes on the README. Gate inside M4 (D2): after L3+L4+L5 and the
mutable-place treatment, re-run the post-V5 census; flat heaps are built
only if more than 5% of signatures remain outside the subset for
`RefCell`-reaching or heap reasons.

### M5 — Proved passes (open-ended)

Functional contracts on the passes whose bugs have cost the most. The
2026-10-26 rewrite re-scopes the list for post-VBD: the dup/drop pair
optimizer loses its subject at V5 — "no implicit copy left to cancel"
(`VALUES_BY_DEFAULT.md` decision 17) — and its pre-VBD items become:

- **`Rc` clone/drop balance**: every explicit `Rc.clone` in `src/` is
  matched by its release on every path. The standing oracle is the Z11
  leak tracker (`yo test --allocator debug` fails a leaking test —
  decision 48's own precondition for deleting the collector); the
  verifier's share is the ghost-counter variant where a module wants the
  stronger statement than the tracker's run-time answer.
- `copy_func_contract_exprs` re-keying, `_canonical_module_path`
  idempotence — unchanged (inductive tree walks; the natural first
  customers for definition-hiding (`opaque`-style) support if M3's
  obligations blow up on whole-definition unfoldings).

Each is a `law` or an `ensures`, each a separate PR.

## Non-goals

- Semantic preservation **on this ladder** (it is
  [`PROVEN_CORE.md`](../backlog/PROVEN_CORE.md)'s goal since 2026-11-13); verifying
  the emitted C or the runtime C
  templates; verifying Z3; verifying the async state machines (FV Open
  Question 7); verifying `Io`-taking functions (they are the effect
  boundary by design).
- An external oracle for the self-verification claim (D5). The Lean
  reference evaluator of [`PROVEN_CORE.md`](../backlog/PROVEN_CORE.md) P1 is an oracle
  for the compiler's output, not for this ladder's verdicts; its P3 is the
  first thing that would check them from outside.
- Making `Pragma.Verify` mandatory for contributors' *user* code. `src/`
  opts in module by module; `runtime` stays the default for everyone else.
  (Amended 2026-11-13: until the flip of
  [`DEFAULT_ON_VERIFICATION.md`](../backlog/DEFAULT_ON_VERIFICATION.md), whose S6a
  rewrites this bullet.)

## Decisions (2026-09-18 — the maintainer asked for the recommended call on each open question)

| # | Question | Decision | Consequence in the plan |
| --- | --- | --- | --- |
| D1 | `verify` vs `verify+` for `src/` modules | *Replaced 2026-12-11 by RV-1's count of functions that are not `ok`, per module (PROVED_BY_DEFAULT; the strict pragma is deleted at DEFAULT_ON_VERIFICATION S6a). It read:* **`verify+` while a module is being annotated, flipped to `verify` in the PR that finishes it.** The ratchet counts only `verify` modules; a `verify+` module contributes nothing to any claim on the ladder | M2–M4 module PRs come in pairs: "annotate under `verify+`" (build stays green, refutations are still errors) and "flip to `verify`" (the claim) |
| D2 | L6 heap model: flat per-type heaps vs singleton `inout` objects | **Singleton `inout` treatment first** for `EvalContext`, `Environment` and `Variable` cells (one live instance per verified call, modeled exactly like a global under L5), **then measure**: if the signatures still outside the subset after L3+L4+L5+singletons exceed 5% of the census, add Burstall-Bornat flat heaps for the remainder; otherwise flat heaps are not built | L6 in M4 starts as an extension of L5, not a new model; the 5% trigger is written into the M4 exit criteria |
| D3 | L7 inference domain | **Zones (difference-bound constraints) plus interval bounds and `len` relations** — the AoRTE shapes are `0 <= i < len(a)` and `j <= i`, which zones capture at O(n²) cost; full octagons are not built unless the measured closure rate on the M2 front-end loops is below 80% | L7 = intervals + zones + Houdini; the 80% number is measured on the M2 modules before M4 starts |
| D4 | Where the comptime operator implementations live | **Fact, not a choice** (looked up): one width-generic core in `src/evaluator/builtins/comptime_numeric_fns.yo` — `apply_bounds(n : i64, ty : TypeValue)` wraps to the width, `check_int_overflow`, `bit_not_int`, `make_int_val`, dispatched by `evaluate_yo_comptime_numeric_functions` over the op name and the `TypeValue`. So M1 task 1 is ~5–10 contracts on the carrier helpers, quantified over width and signedness, **after a small refactor**: the dispatcher extracts `(bits : u8, signed : bool)` from the `TypeValue` once and the pure helpers take those integers, so they verify before L3 exists | M1 task 1 gains the refactor as its first step; the `TypeValue` → `(bits, signed)` extraction is itself contracted (`ensures` bits ∈ {8,16,32,64}) |
| D5 | An external oracle for the M4 claim (K semantics or proof certificates) | **Not in this campaign.** The checks are the verification fixpoint (seed vs tree), the M3 consistency laws between CTFE and the encoding, and the bugged-twin discipline. Revisit only if a certification customer needs independent assurance; if so, Z3 proof logs + a checker written and verified in Yo is the cheaper route (`MATCHING_LOGIC_RESEARCH.md` §8) | Removed from the milestone list; kept as a sentence in Non-goals so nobody re-opens it without a customer |

## References

- [`backlog/FORMAL_VERIFICATION.md`](../backlog/FORMAL_VERIFICATION.md) —
  the verifier; §Non-goals, §The verifiable subset, Open Questions 1, 3, 7.
- [`VALUES_BY_DEFAULT.md`](../archive/VALUES_BY_DEFAULT.md) — the campaign that
  re-spells `src/`: decisions 17 (explicit clones, the optimizer's
  obsolescence), 42, 43 (the verifier rule), 46 (`Rc` read-only), 47
  (immutable bindings), 48 (deterministic `Drop`, the Z11 leak oracle);
  V2c/V5 and B14's verifier alias-model step.
- [`backlog/REFERENCES_AND_ORIGINS.md`](../backlog/REFERENCES_AND_ORIGINS.md)
  — decision 43's origins: the rules L6 and M3 annotate under.
- [`backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../backlog/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md)
  — B0 `--strict`, B1 `law`, B2 lemmas (L9).
- [`reference/MATCHING_LOGIC_RESEARCH.md`](../reference/MATCHING_LOGIC_RESEARCH.md)
  — the declined foundation, its §7 heap-model input (L6) and §8 parked
  external oracle (Open Question 5).
- [`reference/DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md).
- [`archive/BOOTSTRAPPING.md`](../archive/BOOTSTRAPPING.md),
  `scripts/bootstrap/fixpoint_only.sh` — the fixpoint discipline M1 task 4
  extends.
- [`INCREMENTAL_COMPILATION_ZIG_LESSONS.md`](../reference/INCREMENTAL_COMPILATION_ZIG_LESSONS.md)
  — per-definition hashing (L8).
- [`reference/MEMORY_SAFETY.md`](../reference/MEMORY_SAFETY.md) — the unsafe
  boundary = the `assumed()` list.
- External: Dafny (compiler backends written in Dafny, AoRTE-verified);
  Prusti/Viper (ownership-based framing); Frama-C EVA and Astrée
  (abstract interpretation for AoRTE at scale); Houdini (Flanagan &
  Leino, candidate-invariant inference); CompCert and CakeML (what a
  verified compiler is, and that neither is verified in itself).
