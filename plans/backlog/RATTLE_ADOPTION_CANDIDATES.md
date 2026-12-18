# What Yo could take from Rattle

**Status: BACKLOG — research (2026-12-19); nothing adopted until the maintainer decides each item.** Written at
the maintainer's request of 2026-12-18: an audit of [`anthropics/rattle`](https://github.com/anthropics/rattle)
"to see if there is anything we could adopt from it, especially the formal verification aspects." Nothing in
`plans/`, `docs/`, `pack/` or `AGENTS.md` had named Rattle (searched, case-insensitively). Rattle was read at
`3237c1496bb7566637d2bacf51c67d8c984d4e56` (published 2026-12-17) in a clone that was only read; nothing in it
was built, run or sourced. Yo was read at `origin/develop` `e32583c442128373a2e3265af0bb54cf857d3893`. No
program was run through `yo verify` for this document: every "Yo today" claim cites the file and the line it was
read at. Labels: **D** documented (Rattle says it), **I** inferred (from its code or its git data), **A** absent
(not found; the search is named); *Judgment* marks an assessment.

Conventions. Rattle paths are relative to its repository root, and a bare name is Rattle's: `README.md` is its
root; `GUIDE.md`, `REFERENCE.md`, `BY_HAND.md`, `THREAT_MODEL.md` and `THREAT_MODEL_DETAILS.md` are in
`rattle/docs/`; `SKILL.md` is `skills/rattle/SKILL.md` and `errors.md` its `references/errors.md`;
`derivation/README.md` and `proof-terms/README.md` are in `rattle/compiler/proving/`; `overview.md`,
`soundness-record.md` and `soundness-ledger.md` are in `antt/docs/`. A Yo line number counts at `e32583c442`,
except in the three files §8 corrects, where it counts after this document's own insertions. FV is
[`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md), DoV [`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md),
TPD [`THEOREM_PROVING_DIRECTION.md`](THEOREM_PROVING_DIRECTION.md), SV
[`SELF_VERIFICATION.md`](SELF_VERIFICATION.md), and the manual `docs/en-US/FORMAL_VERIFICATION.md`. DA1–DA7 are
the Dafny catalogue's candidates, AV1–AV11 the Aeneas/Verus one's and LE1–LE8 the Lean one's.

Companions, which this document builds on and does not repeat: [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md)
(the mutation gate, the distrust lane, the claim rules), [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md)
(D2, D6, D7, D12; the planned mutation gate), [`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md)
(D6, D7, D11a, D14, D15), [`THEOREM_PROVING_DIRECTION.md`](THEOREM_PROVING_DIRECTION.md) (the non-goals; lemma
scoping), [`THEOREM_PROVING_NEXT.md`](THEOREM_PROVING_NEXT.md) (T1, T4a),
[`PROVEN_CORE.md`](PROVEN_CORE.md) (the proved core the output is checked against),
[`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) (§3.3, trait laws),
[`DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md) (why no proof assistant),
[`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) (DA3, DA5; its form),
[`FSTAR_ADOPTION_CANDIDATES.md`](FSTAR_ADOPTION_CANDIDATES.md) (F2, F12),
[`AENEAS_VERUS_ADOPTION_CANDIDATES.md`](AENEAS_VERUS_ADOPTION_CANDIDATES.md) (AV8) and
[`LEAN_ADOPTION_CANDIDATES.md`](LEAN_ADOPTION_CANDIDATES.md) (P2).

## 0. The verdict in five sentences

1. **What it is.** A "Rust-like, dependently-typed language" (`README.md:8` D) from Anthropic PBC, published
   2026-12-17 as a "Research preview. Not maintained and not accepting contributions." (`README.md:3` D): one
   parentless commit, 59,151 files.
2. **How it verifies.** Without an SMT solver. A contract is a proposition of AnTT, a proof assistant; the
   compiler turns each function's ownership derivation into named goals; a kernel rechecks each proof term; a
   theorem carries MIR's proofs to x86-64 bytes. The front end is trusted (`README.md:38` D).
3. **Maturity.** Large and young. A verified zlib, a ray tracer and an expression compiler; Mathlib translated
   ("over 230,000 theorems", `README.md:52` D). x86-64 Linux only (`rattle/README.md:25` D); the kernel has
   "days of attack behind it, not months" (`antt/docs/overview.md:62` D); 31 false statements accepted since
   August, 8 open (`antt/docs/overview.md:79` D).
4. **What Yo lacks is not a verifier feature.** It is an executed distrust programme around a verifier: a threat
   model, planted-fault counts by layer, cache oracles, altered-text sweeps and a public soundness record. Yo has
   planned each (FV `:1821-1836`; SV `:259-295`) and built none. The rest is a few habits of diagnostics.
5. **What it confirms, and the top three.** Yo's direction: a proof assistant does not remove the invariant, and
   a proof takes "twenty runs or more" (`SKILL.md:18`, `:22` D). Top three: RA2 the mutation gate with a
   soundness record; RA1 a threat-model page for `yo verify`; RA3 a cache oracle, warm against cold, over
   `tests/spec`.

## 1. What had been said before this audit

| Doc | What it says | What this audit adds |
| --- | --- | --- |
| SV `:111-121` | No SMT-contract language has verified its own compiler; "M4 would be a first of its kind" | Rattle's compiler is written in Rattle and proved, in a proof assistant, to a theorem over bytes; "first" is "first for an SMT-checked one" (§8 item 1) |
| SV `:55-60`, TPD `:231` | Semantic preservation "needs a formal semantics of Yo and of C11 in a proof assistant" | Rattle formalizes only its IR and the machine, and trusts its front end: that is `PROVEN_CORE.md`'s split, and Rattle shows its price (§8 item 2) |
| SV `:247` | A proof assistant would not make M4 cheaper: "every loop still needs its invariant, now proved by hand" | The invariant is stated by hand and discharged by tactics; the lemmas are by hand (§8 item 3) |
| LEAN `:294-303` | "~10k lines of kernel under ~400k lines of elaborator and tactics" | AnTT's table counts Lean's kernel at 5,850 lines (20,000 with its runtime) under 219,000, and cites its public record of 8 soundness fixes (§8 item 4) |
| the rest of `plans/` | Nothing: no document names Rattle | §2 and §3 |

## 2. What Rattle is

| Part | What it is | Evidence |
| --- | --- | --- |
| `rattle/` | The language: a compiler written in Rattle, the program logic, the library, examples, tests, docs | `README.md:20` D; `rattle/README.md:75-90` D; 7,643 `.rt` files I |
| `antt/` | "the dependent type theory and proof assistant in which contracts and proofs are written": predicative Cartesian cubical type theory with higher inductive types, a Rust kernel that rechecks each elaborated term, an elaborator, tactics, a library after Lean's, and `mathlib/`, a translation of nearly all of Mathlib | `README.md:21` D; `antt/README.md:7`, `:12`, `:15` D; `README.md:52` D; 40,533 `.antt` and 2,037 `.rs` files I |
| `x86-model/` | A formal model of x86 processors and Linux user processes, written twice (Lean and AnTT), a runner that boots Linux on it, and a small verified compiler | `README.md:22` D; `x86-model/README.md:3-11`, `:57` D |
| `skills/` | Two agent skills in the Agent Skills format, `rattle` and `antt` | `README.md:65` D; `AGENTS.md:3-8` D |

How they relate: `rattle` is not built without the other two. The compiler "is written in Rattle and bootstraps
from AnTT" (`rattle/README.md:11` D): stage 0 is AnTT built by Cargo, stage 1 a compiler that AnTT runs, then
self-hosting up to two O3 builds that "must match stage 4 byte for byte" (`rattle/bootstrap/README.md:9-16` D).
`rattle/antt/lib` and `rattle/antt/port` are symlinks into `antt/` (I: `ls -la rattle/antt`). The backend's
theorem is stated against the x86 model (`rattle/compiler/backend/refinement/README.md:21` D), and a build needs
"the x86 model in `../x86-model`" (`rattle/README.md:55` D). Sizes (I: `find`, `wc`): `rattle/logic` is 1,984
`.antt` files and 386,012 lines; `antt/kernels` (`judge`, `proved`) is 43,925 lines of Rust. Git: one commit, no
parents, 13,274,239 lines added (I: `git log`, the GitHub API).

## 3. How it verifies

- **Spec language.** `requires { P }` and `ensures { Q }` whose text is an AnTT proposition that "never runs"
  (`GUIDE.md:63` D). Around them: `#[never_panics]`, `#[total]`, `#[unconfined]`, `#[partial]`, `total_if { P }`,
  `panics_only_if { P }`, a named clause (`ensures sum { … }`), `canceled`, `requires io`, `always io`,
  `ensures io`, `requires*` and `ensures*` for raw memory, and `spec { … }`, a limit on what a call may do
  (`REFERENCE.md:128-135`, `:186-197` D). A function with no contract still promises "no undefined behavior and
  does no IO" (`GUIDE.md:90` D). A type's invariant is a `ghost` field, and an `impl Model` says what a clause
  sees a type as (`GUIDE.md:110-139` D). Loop invariants and measures are records in `proofs/Invariants.antt`
  (`GUIDE.md:181` D); `prove! { P }` states a fact that later goals may use (`GUIDE.md:171-179` D). Two-state
  names are `x.now`, `x.old`, `x.new` (`GUIDE.md:99` D). A: no refinement type; a refinement is a `ghost`
  predicate on a field.
- **Logic and encoding.** No SMT solver and no symbolic execution. A function's goals are the fields of a record
  type `NAME-needs`; "Each goal takes a record of what is known on the way to it"
  (`proof-terms/README.md:12` D). The borrow checker's answer chooses a derivation, "the typing rules that prove
  a typed body" (`derivation/README.md:3` D), and "AnTT checks that proof, so nothing here is trusted"
  (`proof-terms/README.md:3` D). The program logic is Iris's and RustBelt's (`README.md:97` D) over MIR as a
  choice tree (`rattle/logic/README.md:29` D). I: `z3`, `cvc5` and `smtlib` occur in 10 files of `rattle/`,
  `antt/crates`, `antt/docs` and `skills/`, all prose or tests, none under `compiler/proving` or `logic`.
- **Automation against manual effort.** "Rules handle ownership, and authors handle values"
  (`derivation/README.md:7` D). No tactic runs unless `proofs/` asks; a crate may set a `default_tactic`, which
  "calls `grind_qf`, and then `grind` with that set" (`derivation/README.md:61`, `:76` D). "Tactics do no
  induction" (`SKILL.md:177` D): a lemma is written by cases and a recursive call. Raw pointers, and "some safe
  code", are proved by hand in separation logic (`BY_HAND.md:3` D). A proof takes "twenty runs or more"
  (`SKILL.md:22` D). A: no invariant inference.
- **Arithmetic.** Mathematical: "a `u8` is a natural number and a `Vec` is a list" (`GUIDE.md:71` D); a signed
  integer is `ℤ` (`REFERENCE.md:113` D). Overflow, a zero divisor, an overflowing quotient, a shift at or past the
  width, an out-of-bounds index, a cast that does not fit and a NaN are each an obligation (`GUIDE.md:199-209`
  D); `wrapping_add` is explicit (`GUIDE.md:211` D). In a clause `-` stops at 0 and a division by 0 gives 0
  (`THREAT_MODEL_DETAILS.md:119` D). A `usize` may be 32 bits unless the crate says
  `#![targets("x86_64-linux")]` (`GUIDE.md:208` D). Literal cases owe nothing (`derivation/README.md:46` D).
- **Memory and aliasing.** MIR's undefined behavior "has no aliasing rules and treats the heap as ordinary
  library code"; an access past a heap allocation, a use after free and a double free are "ruled out by the
  contracts of `core`, `alloc`, `heap`, `global` and `std`" (`THREAT_MODEL_DETAILS.md:19` D). Ownership comes
  from a Polonius-style borrow checker (`README.md:96` D); under threads "memory changes hands only through a
  release and an acquire" (`rattle/logic/README.md:34` D).
- **Trusted base.** AnTT's kernel, elaborator and cache; the front end; the definitions (MIR's semantics, the
  program logic, the statements of the theorems, the library's contracts); the x86 and Linux models; the driver;
  the `rattle` executable; Bazel and its caches (`THREAT_MODEL.md:19-27` D). "The borrow checker and proof
  generator are not trusted" (`:29` D). The kernel is 17,238 lines and the elaborator 410,123, both on trust
  (`antt/docs/overview.md:49`, `:53` D). A slow kernel was "verified via Aeneas", and "We have not published the
  proof itself" (`antt/README.md:69`, `:87` D).
- **Counter-example, limit, unknown.** A failure is an open goal, printed with its facts (`GUIDE.md:147` D). A
  tactic that stops "names the limit, such as the steps, the case splits (600) or their depth (60 …)"
  (`antt/docs/primer-tactics.md:684` D), and "If `grind` stops at its own limit, that says nothing of the goal"
  (`SKILL.md:185` D). Values that break a goal appear only when `grind_qf` or `omega` prints them (`SKILL.md:186`
  D). A limit ends "with exit status 3" where a refusal ends with 1 (`antt/docs/overview.md:32` D). Some valid
  functions get "compiler bug: the proof generated .. doesn't check" (`REFERENCE.md:525` D), and a crate of 3,000
  generated functions can exceed a limit "which `rattle` has no option to raise" (`REFERENCE.md:528` D).
- **Proofs and tests.** "`#[test]` functions" are verified with the crate (`GUIDE.md:30` D). Yet "a verdict
  doesn't show that a program gets anywhere before it runs out of memory or stack. Only running the verdict's
  own executable does" (`THREAT_MODEL_DETAILS.md:27` D), because "the backend's theorem allows a stack overflow
  at any call" (`THREAT_MODEL.md:15` D). The logic's tests "come with a broken twin" (`rattle/logic/README.md:88`
  D).
- **Coverage, debt, waivers.** A: no coverage metric (searched `rattle/docs` and `skills/rattle` for
  "coverage"). Debt is explicit: `proved = False`, `unproved` modules, axioms listed in the build file and by
  every dependent crate, `sliced` verdicts (`REFERENCE.md:71-75` D; `GUIDE.md:193` D); "a verified crate can't
  depend on" an unproved one (`GUIDE.md:33` D).
- **Scale.** "Type checking is parallel and cached at the declaration level … Definitions are opaque by
  default", and Mathlib is checked "in about six minutes on 16 cores" (`antt/README.md:14` D).
  `bazel run //PACKAGE:NAME.dev -- --only PREFIX` rechecks what changed (`GUIDE.md:32` D). "No lemma grows with
  the function. The proof is cut at each join, at each loop's head, and after a few statements"
  (`proof-terms/README.md:28` D). The cache is keyed by SHA-256 (`THREAT_MODEL_DETAILS.md:224` D).
- **Diagnostics.** Each open goal prints "the facts that it may use, and the text to paste. Never guess a name:
  copy it." (`SKILL.md:17` D), and a wrong field name "lists them all" (`errors.md:11` D). Against that, "No
  command prints what a clause resolves to" (`THREAT_MODEL_DETAILS.md:105` D); a misspelled constructor binds a
  variable and "AnTT's warning isn't shown" (`THREAT_MODEL_DETAILS.md:114` D).
- **Proofs and compilation.** "None of these is checked at run time" (`REFERENCE.md:411` D). Contracts are
  proved of MIR, and `IsCompiledFrom` says that every fair run of the executable corresponds to a fair run of
  its MIR (`rattle/compiler/backend/refinement/README.md:3-7` D), for a program without foreign code; with
  foreign code each contract is an axiom and the theorem is about MIR alone (`THREAT_MODEL.md:45` D). An unproved
  build "makes no guarantees … even safe code can corrupt memory" (`rattle/README.md:42` D).

## 4. Yo beside Rattle

| | Rattle | Yo today |
| --- | --- | --- |
| Spec language | AnTT, a second language (`GUIDE.md:63` D) | contracts in Yo itself (the manual `:21`) |
| Discharger | a kernel over proof terms; `grind`, `omega`, `cc`, `rw` (`antt/docs/overview.md:29` D) | Z3, pinned, `:rlimit` budgets (FV D2, D7) |
| Integers in a spec | `ℕ` and `ℤ`; overflow is always an obligation | exact-width bit-vectors (FV D6); an obligation only under `--elision` (DA3) |
| Proved of | MIR, carried to x86-64 bytes | the evaluated program; the C output is not covered (SV `:55-60`) |
| Trusted | kernel, elaborator, cache, front end, models, driver (`THREAT_MODEL.md:19-27` D) | Z3, the encoder, the walk, the cache, `assumed()` (SV `:259-295`) |
| Termination | `#[total]`; a measure per `while` and `loop` (`SKILL.md:162` D) | opt-in `decreases` (FV D12) |
| Assumptions | axioms opt-in, printed, written to a file (`THREAT_MODEL.md:45` D) | `assumed()` counted and named on each `ok` line (the manual `:776`) |
| Distrust nets | planted faults, laws, cache oracles, a reference checker, altered texts (`antt/docs/soundness-record.md:743-780` D) | 136 negative fixtures; the mutation gate, the distrust lane and the verdict fixpoint are planned |

**Already agreed.** Both refuse an unproved build the name "verified": Rattle's `--unproved` build "makes no
guarantees" (`rattle/README.md:42` D), and Yo's D6 keeps every runtime check where a proof is absent (`verify+`
and the runtime mode). Both make termination opt-in: a crate says `#![total]` (`GUIDE.md:97` D), a function says
`decreases` (FV D12). Both test a proof tool against a broken twin: `rattle/logic/README.md:88` D, and Yo's twin
discipline under `tests/spec/fixtures/negative` (FV `:1823-1824`).

## 5. Candidates

| Id | Candidate | Rattle source | Verdict | Size | Touches | Earliest |
| --- | --- | --- | --- | --- | --- | --- |
| RA1 | A threat-model page for `yo verify` | `THREAT_MODEL.md:7-29` D | **Adopt** | S | SV; a new `plans/reference/` page | now |
| RA2 | The mutation gate, with a per-layer soundness record | `antt/docs/overview.md:62` D | **Adopt** | M | FV `:1821`; SV `:273` | now |
| RA3 | A cache oracle: warm equals cold | `antt/docs/soundness-record.md:757` D | **Adapt** | S | the verifier cache; `test.yml` | now |
| RA4 | A planted-claim sweep over the valid fixtures | `antt/docs/soundness-record.md:770` D | **Adapt** | S–M | `tests/spec`; a script | now |
| RA5 | Scoped default lemma sets (T1's scoping question) | `derivation/README.md:76` D | **Adapt** | S, or M with T1 | TPD `:128`; T1 | syntax after 0.3 |
| RA6 | Paste-ready skeletons; a wrong name lists the scope | `derivation/README.md:35` D | **Adapt** | S | diagnostics; cli-diff | now |
| RA7 | "Ran out" and "refused" differ by exit status; the knob is named | `antt/docs/overview.md:32` D | **Adapt** | S | `src/cli.yo`; cli-diff | now |
| RA8 | An anti-shortcut rule for agent provers | `SKILL.md:24`, `:222` D | **Adapt** | S | `pack/`; the instructions | now |
| RA9 | Type invariants owed as late as possible | `derivation/README.md:51` D | **Adapt** | M | FSTAR F2; FV D11 | after 0.3 |
| RA10 | Cuts at joins and loop heads | `proof-terms/README.md:28` D | **Study** | M | E2; T4a | after T4a |
| RA11 | A trust report per run | `antt/docs/overview.md:58` D | **Adapt** (it is AV8 and DA5) | S | `DAFNY_ADOPTION_CANDIDATES.md` DA5 | with AV8 |
| RA12 | Overflow obligations where checks are erased | `GUIDE.md:199` D | **Reject**: it is DA3 | — | DA3; DoV D6, D7 | — |
| RA13 | Contracts in a proof assistant | `README.md:26` D | **Reject** | — | TPD `:118-124` | — |
| RA14 | A second kernel rechecks a verdict | `rattle/bootstrap/recheck/README.md:3` D | **Reject** | — | SV `:252` | — |
| RA15 | Agent skills shipped in the repository | `README.md:65` D | **Reject** | — | `tests/cli-cases/skills-removed` | — |
| RA16 | Trait laws owed by a handwritten `impl` | `GUIDE.md:266` D | **Study** | S to measure | `SPEC_AND_PROOF.md` §3.3 | — |

### RA1 A threat-model page for `yo verify`

**Rattle.** One page states "What a verified build guarantees" and then what is trusted, one line per part
(`THREAT_MODEL.md:7-29` D); a second page gives each part a "what a bug there could do" column
(`THREAT_MODEL_DETAILS.md:204-220` D), a list of what "says less than their names may suggest" (`:54` D) and the
holes (`THREAT_MODEL.md:51-59` D).

**Yo today.** The manual covers what a proof rests on for `assumed()` only (the manual `:735-777`); SV covers
seed and tree parity, the mutation gate and the distrust lane (SV `:259-295`). A: no page lists Z3, `encode.yo`,
`vc.yo`'s walk, the CTFE values it folds, the cache, the driver's exit mapping, `assumed()` and the seed chain
with what a bug in each could do (searched the manual's headings and `plans/` for "trusted base" and "threat").

**Proposal.** `plans/reference/VERIFIER_TRUST.md`: the sentence an `ok` licenses, the table just named with each
part's net (twin corpus, mutation score, fixpoint, cache oracle), then the known holes.

**What a model writes:** nothing new. One that states what a proof rests on cites the page instead of inferring
it from the manual.

**Cost and risk.** S, docs. The risk is a page that promises more than the verifier delivers, which the claim
markers (SV `:82-84`) exist to prevent. No surface, so the freeze at v0.2.94 (`plans/ROADMAP.md:30`) is not
touched; the page lives in `plans/`, because the manual describes only the current language.

**Verdict: adopt, S. Confidence 90%.** Enforcement: its numbers carry claim markers (SV `:76-107`);
`scripts/check-issue-refs.sh` for the issues it names. Affects: SV's Trust section; DoV D13's "what a build
fails on".

### RA2 The mutation gate, with a per-layer soundness record

**Rattle.** "Of 1,553 faults planted in the old kernel the suite catches 1,537, and of 7,081 planted in the main
one … 4,710; most of the rest are argued to be harmless" (`antt/docs/overview.md:62` D). Each kernel change gets
"a second opinion (5 mutants a fixture)" (`antt/docs/soundness-record.md:779` D); a row "where the nets are thin"
names what no net saw (`:775` D); the kernel's invariants are "each stated so it can be tested"
(`antt/docs/soundness-ledger.md:7` D).

**Yo today.** The gate is planned with its oracle rules (FV `:1821-1836`) and is SV's third leg (SV `:273-282`);
the corpus is 136 files under `tests/spec/fixtures/negative`. A: no mutant was ever planted in `src/verifier/`,
so no survivor count exists.

**Proposal.** Build it with Rattle's accounting: (1) every planted fault gets a row naming its layer (an
`encode.yo` operator, a `vc.yo` walk rule, a verdict mapping in `driver.yo`, the cache key), the fixture that
killed it, or `equivalent` or `harmless` with one line of argument (FV `:1828-1830` already names the survivors
list); (2) per PR touching `src/verifier/`, five mutants per changed function; (3) caught/planted per layer,
published and re-derived (SV `:76-107`).

**What a model writes:** nothing new. One that edits `src/verifier/` adds a row per planted fault to the
soundness record.

**Cost and risk.** M. The cost is a rebuild per mutant, which FV `:1830-1833` accepts for the PR scope. D7 makes
every mutant's verdict deterministic, so nothing conflicts with D1–D17, the seed chain or the SMT encoding. The
risk is a number that flatters: a hand-audited sample of kills and escapes lands first, as SV `:103-107`
requires of any ratcheted number.

**Verdict: adopt, M. Confidence 85%.** Enforcement: `scripts/verify-mutation-gate.sh`, a committed score under
the re-derived-numbers rule, one `tests/internal` file per layer.

### RA3 A cache oracle: warm equals cold

**Rattle.** "For a verdict of record, use an empty cache folder of its own … or `--no-cache`: stale yeses over a
kept cache are known" (`antt/docs/overview.md:58` D); of 31 false statements, 21 came "over the cache" (`:79`
D); "cache oracles: 627 + 212 scenarios, 0 failures … 13,144 warm checks" (`antt/docs/soundness-record.md:757`
D). I: `antt/crates/antt/tests/cli_twin_cache.rs:8` holds a cached report "to a report without" after each of a
row of edits (test at `:103`).

**Yo today.** `--no-cache` exists (`src/verifier/driver.yo:70-71`) and only conclusive verdicts are cached
(`:455-463`). A: the only cache test found is `tests/cli-cases/cache-gc-verify-cache`, which runs a fake solver;
nothing runs `tests/spec` warm and cold and compares.

**Proposal.** `scripts/verify-cache-oracle.sh`: run `tests/spec` with an empty `YO_VERIFY_CACHE_DIR`, run it
again warm, and diff `--format json`. Under D7 the two must be identical, not merely agree on each verdict.

**What a model writes:** nothing new. One that quotes a verify result names the cold run as the run of record.

**Cost and risk.** S: a script and a CI job; the risk is a second `tests/spec` run per battery, which the job
can take nightly.

**Verdict: adapt, S. Confidence 90%.** Enforcement: the script, in `test.yml` and in `merge-gate`'s `needs:`;
the manual names `--no-cache` as the run of record. It guards a component with a filed bug already
([`issues/fixed/2026-11-04-the-verify-cache-stores-wall-clock-unknown-verdicts-and-keys-on-the-pinned-z3-version-not-the-binary.md`](../../issues/fixed/2026-11-04-the-verify-cache-stores-wall-clock-unknown-verdicts-and-keys-on-the-pinned-z3-version-not-the-binary.md)).

### RA4 A planted-claim sweep over the valid fixtures

**Rattle.** "a program plants ill-typed or unresolved fragments at every place of the accepted fixtures: 265,348
in the first night, 286,275 in the last; admitted only in dead text, by design, or at listed faults"
(`antt/docs/soundness-record.md:770` D); nightly "altered texts … 24 of 24 controls fired" (`:756` D).

**Yo today.** The twin discipline is "manual and per-fixture" (FV `:1823-1824`); the Dafny audit found a class
it missed, a payload enum with no sort, reported as `solver-error`
([`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) §4.4). A: no script edits every valid fixture at
every clause.

**Proposal.** For each file of `tests/spec/fixtures/valid` and `elision`, for each clause and each integer
literal, emit edits (negate a comparison, drop a conjunct, move a bound, swap a callee) and require each edit to
end `refuted`, `unproven`, or as the original with a row in an allow-list that states why. `solver-error`, a
crash or a hang is a bug.

**What a model writes:** nothing new. One that adds a valid fixture expects each planted edit of it to be
refused, and lists any that is not.

**Cost and risk.** S–M. The risk is the run's length, which a per-file time cap and a nightly schedule bound.

**Verdict: adapt, S–M.** Enforcement: `scripts/verify-planted-claims.py` and
`tests/spec/fixtures/planted-allowlist.tsv`, which may only shrink, as RV-1 does.

### RA5 Scoped default lemma sets

**Rattle.** `pub ruleset default_tactic = (auto, append-nil, append_assoc)` (`SKILL.md:132` D);
"`m-default_tactic` covers only the functions whose names start with `m` … and the longest match wins"
(`derivation/README.md:76` D); an answer to one goal overrides it (`:63-68` D); a lemma joins the set only if
"It has to be `pub`, and above that line" (`SKILL.md:177` D).

**Yo today.** Lemma scoping is TPD's open question 1 (TPD `:128`), recommended as "explicit opt-in per function
or module, plus one curated default group" (TPD `:84`).

**Proposal.** Take Rattle's answer for T1: a set declared once per module with a longest-prefix match; a
per-obligation answer overrides it; a lemma must be public and declared above; the std library names its sets by
what they bridge (`with_elements`, `with_powers`; `SKILL.md:192-202` D). A set is a list of lemma names, so it
passes TPD's test for a tactic (TPD `:118`).

**What a model writes:** today, the per-function opt-in T1 designs; after 0.3, one declaration per module naming
the lemma set its proofs use.

**Cost and risk.** S for the rule, M with T1. The syntax waits for after 0.3, whose surface is final
(`plans/ROADMAP.md:33`); until then, per-function opt-in only.

**Verdict: adapt. Confidence 75%.** Enforcement: a `tests/spec` fixture; T4a's instantiation counts before and
after.

### RA6 Paste-ready skeletons; a wrong name lists the scope

**Rattle.** "The compiler prints each open goal with what it knows, and then declarations to paste for the
invariants and the first answer" (`derivation/README.md:35` D); a wrong field such as `known.zzz` "lists them
all", and `record { zzz = tt }` lists a record's goals (`errors.md:11` D).

**Yo today.** A refutation prints a model (the manual `:1513`) and the planned shape carries a hint (FV
`:838-866`). A: nothing prints what a loop head knows as an `invariant(...)` skeleton, and an unbound name in a
clause is not reported with the names in scope.

**Proposal.** (1) On an `ensures#N` that fails after a loop, print one commented line per fact the head holds
(`old(x)`, `xs.len()`, the last call's `ensures`) as an invariant skeleton. (2) An unbound name in a spec clause
lists the clause's scope.

**What a model writes:** nothing new. One that fixes a failed `ensures` pastes the printed skeleton and fills
it, instead of guessing an invariant.

**Cost and risk.** S each. The risk is a skeleton that states a fact the loop does not keep, which the next
verifier run refutes.

**Verdict: adapt, S each.** Enforcement: negative fixtures that pin the text, read through
`scripts/cli-diff-test.sh`.

### RA7 "Ran out" and "refused" differ by exit status; the knob is named

**Rattle.** Limits end "with exit status 3" and a refusal with 1 (`antt/docs/overview.md:32` D); at the memory
limit "antt ends at once with exit status 3" (`antt/docs/tooling.md:374` D); a stopped tactic "names the limit"
(`antt/docs/primer-tactics.md:684` D); and "The error names the option that raises the limit"
(`REFERENCE.md:452` D).

**Yo today.** `Unproven(reason)` (`src/verifier/driver.yo:110-111`), "non-zero exit if anything fails" (the
manual `:11`), one retry at 20× (the manual `:1484-1488`). A: no exit status separates a give-up from a
refutation (grepped `src/cli.yo` for an exit-code table), and the `UNPROVEN` line does not name `--rlimit`; the
manual's table does (the manual `:1516`).

**Proposal.** `yo verify` exits 2 when every failure is a give-up and 1 on a refutation; an rlimit `unproven`
prints the current budget and `--rlimit`.

**What a model writes:** nothing new. One that meets exit status 2 raises `--rlimit` or splits the obligation;
one that meets 1 fixes the contract or the code.

**Cost and risk.** S. D15 is unchanged: the build still fails on a give-up. The risk is a script that tests for
`rc == 1` and reads 2 as success, which the cli-case golden and the manual's line cover.

**Verdict: adapt, S. Confidence 80%.** Enforcement: a cli-case golden.

### RA8 An anti-shortcut rule for agent provers

**Rattle.** "Never get a pass by weakening a contract, strengthening a `requires`, or adding `proved = False`,
`unproved` or `axioms`, unless you were asked to. If a claim can't be proved, say which goal is open and why."
(`SKILL.md:24` D). And: "A contract can be too weak and still prove. Cover each case of the result and the new
state, then break the body on purpose and check that the build refuses it." (`SKILL.md:222` D).

**Yo today.** `unspecified` and `trivial` are errors (DoV D11a) and the contract and call probes exist (the
manual `:741-752`). A: no such sentence in `pack/context.md`, `.github/instructions/` or the manual (grepped for
"weaken" and "strengthen a requires").

**Proposal.** Four sentences in `pack/context.md` and `yo-design.instructions.md`: do not weaken an `ensures`,
strengthen a `requires`, add `assumed()` or drop the pragma to get a pass; name the obligation that is open and
why; before calling a contract done, break the body and confirm the refusal.

**What a model writes:** nothing new. One that cannot close an obligation reports it by name, instead of
weakening a contract to close it.

**Cost and risk.** S, docs. No risk beyond a longer instruction file.

**Verdict: adapt, S, docs. Confidence 85%.** Enforcement: the same text in `pack/` and the instruction file
(`scripts/check-embedded-yo.sh` for any block).

### RA9 Type invariants owed as late as possible

**Rattle.** `ghost even: { n % 2 ≡ 0 }` is a field that "only exists in proofs": "Code that creates or modifies
an `Even` has to prove it, and any code that has an `Even` can assume it" (`GUIDE.md:118-121`, `:138` D). The
obligation is "asked for as late as possible … just before a changed value is used whole"
(`derivation/README.md:51` D).

**Yo today.** Type invariants are deferred (FV D11), and FSTAR F2 proposes ghost fields with no rule for when
the invariant is owed.

**Proposal.** F2 takes the late rule: owed at construction and at the last mutation before a whole-value use,
the end of a borrow or an `await`; assumed by every holder.

```yo ignore
Even :: struct(n : u8, ghost(even : (n % 2 == 0)));   // sketch of F2 with RA9's rule; not Yo today
```

**What a model writes:** a `ghost` field's invariant, F2's surface and not Yo today, owed where RA9 says.

**Cost and risk.** M, new surface, after 0.3. The risk is an invariant owed too late: a mutation that is
observed through a borrow before the borrow ends.

**Verdict: adapt, as F2's evidence.** Enforcement: a `tests/spec` fixture and an obligation id such as
`invariant_of-x`.

### RA10 Cuts at joins and loop heads

**Rattle.** "No lemma grows with the function. The proof is cut at each join, at each loop's head, and after a
few statements" (`proof-terms/README.md:28` D); I: `rattle/compiler/proving/proof-terms/src/certificate/cuts.rt`,
361 lines.

**Yo today.** E1 landed; E2's `assert_by` is planned (TPD `:89-91`); facts accumulate along straight-line blocks
(TPD `:90`).

**What would decide:** T4a's instantiation counts and the rlimit used, before and after dropping at a join the
facts that mention no variable live after it.

**What a model writes:** nothing new.

**Cost and risk.** M in `vc.yo`. The risk is a goal that needed a dropped fact and ends `unproven`, which the
fixture below would show as a larger rlimit.

**Verdict: study.** Enforcement: a fixture that asserts the rlimit used.

### RA11 A trust report per run

**Rattle.** "`antt report` lists what a run took on trust: cached items, axioms, holes, extensions, and
interface files" (`antt/docs/overview.md:58` D); verifying prints each axiom's name and type and writes
`NAME.verdict.axioms` (`THREAT_MODEL.md:45` D; I: `rattle/compiler/cli/rattle/src/proofs.rt:531`).

**Yo today.** An `ok` line names what it "rests on assumed" (the manual `:776`); cache hits are reported
(`src/verifier/driver.yo:9`).

**Proposal.** It is AV8 and DA5 ([`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) DA5), which
should add the cached verdicts, the unproved `law`s, the solver pin and the compiler version.

**What a model writes:** nothing new. One that quotes a run quotes its trust report.

**Cost and risk.** S. No risk: the report adds a line and changes no verdict.

**Verdict: adapt, S, with AV8.** Enforcement: a cli-case golden.

### RA12 to RA16, briefly

- **RA12, reject.** "Rattle doesn't check for overflows or out of bounds indices at run time. Instead, each of
  these operators creates a proof obligation." (`GUIDE.md:199` D). It is DA3: a build that erases a check must
  owe it. Evidence for DA3 and S6b.
- **RA13, reject.** A kernel of 17,238 lines and an elaborator of 410,123 are on trust
  (`antt/docs/overview.md:49`, `:53` D), against Z3 and the encoder
  ([`LEAN_ADOPTION_CANDIDATES.md`](LEAN_ADOPTION_CANDIDATES.md) P2). TPD's non-goals bind (TPD `:118-124`).
- **RA14, reject.** `recheck.sh` checks a verdict "with only AnTT" (`rattle/bootstrap/recheck/README.md:3` D).
  Certificates are parked (SV `:252`), and compiler-trusting procedures stay out of the trusted path (TPD
  `:121`).
- **RA15, reject.** The skills are shipped in the repository (`README.md:65` D). Yo deleted `yo skills`
  (`tests/cli-cases/skills-removed`); the content of Rattle's error table (`errors.md:5` D) is already the
  manual's (the manual `:1509-1520`).
- **RA16, study.** "A handwritten `PartialEq` or `Ord` impl has to prove that it's lawful" (`GUIDE.md:266` D).
  A law can already be stated ([`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) §3.3). What would decide:
  how many handwritten `Ord` and `Eq` impls in `std/` a verified caller relies on.

## 6. Rejected, with the reason

| Item | Rattle | Why |
| --- | --- | --- |
| Termination by default | `#![total]` (`GUIDE.md:97` D) | Rattle opts in too, per crate; FV D12 stands |
| Verifying `#[test]` functions | `GUIDE.md:30` D | DoV D14: a test file is run, not proved |
| `asm fn` proved against a machine model | `GUIDE.md:270` D | Yo has no machine model |
| Linear-by-default types | `GUIDE.md:213-232` D | a type-system change, not a 0.3 item |
| A Bazel-driven build, a `fuel` attribute | `REFERENCE.md:66` D | Yo's build DAG is `build.yo` |
| Panics abort with `SIGILL`, no unwinding | `GUIDE.md:236` D | Yo has one kind of exit already (`AGENTS.md`) |
| Mathlib, univalence, higher inductive types | `antt/README.md:12` D | TPD `:122` |

## 7. Order

1. **RA3, the cache oracle.** One script, no surface, and it guards a component with a filed bug.
2. **RA4, the planted-claim sweep.** One script over fixtures that exist; it finds bugs before it measures
   anything.
3. **RA1, the threat-model page.** A day of writing, and the page RA2's numbers are published on.
4. **RA2, the mutation gate with a soundness record.** The largest item, and the one the two pages above make
   readable.
5. **RA7, RA6, RA8.** Small diagnostics and instruction changes, each independent, in any order.
6. **RA5, RA11, RA9, RA10.** RA5 and RA11 wait for T1 and AV8; RA9 waits for 0.3; RA10 waits for T4a's counts.

None of RA1 to RA16 is adopted by this document. Each is the maintainer's decision.

## 8. Corrections to the record

1. **SV `:111-121`, the precedents.** It named CompCert and CakeML "in Coq and HOL4, not in themselves".
   Rattle is a contract language whose compiler is written in itself and proved: "Each crate of `compiler/` has
   contracts and a theorem" and "No module of those proved crates is left unproved, outside a test"
   (`THREAT_MODEL_DETAILS.md:46` D), with a backend theorem to bytes
   (`rattle/compiler/backend/refinement/README.md:3` D). "No SMT-contract language has verified its own
   compiler" stands; "M4 would be a first of its kind" now reads "the first for an SMT-checked one", and a
   dated note records the precedent (SV `:135-140`).
2. **SV `:55-60` and TPD `:231`.** "It needs a formal semantics of Yo and of C11 in a proof assistant." Rattle
   formalizes only its IR and the machine and says so: "Because the surface language does not currently have
   defined semantics, the frontend's compilation of Rattle source to MIR is trusted" (`README.md:38` D).
   `PROVEN_CORE.md`'s "Core Yo" is that split already; both places now record Rattle as its precedent and its
   price, a machine model that is "tested, not proved" (`README.md:74` D).
3. **SV `:247`.** "Every loop still needs its invariant, now proved by hand." In Rattle the invariant is stated
   by hand (`GUIDE.md:181` D) and its goals are discharged by `grind_qf` and then `grind`
   (`derivation/README.md:76` D); by hand are the lemmas, because "Tactics do no induction" (`SKILL.md:177` D).
   The conclusion stands; "proved by hand" overstated, and the row now says what is by hand.
4. **[`LEAN_ADOPTION_CANDIDATES.md`](LEAN_ADOPTION_CANDIDATES.md) `:294-303`.** "~10k lines of kernel under
   ~400k lines of elaborator and tactics." AnTT's table counts Lean's kernel at 5,850 lines (20,000 with its
   runtime) and the whole at 219,000 (`antt/docs/overview.md:100` D; code without comments and tests, `:45`
   D). The trust argument beside it now also cites the public record: "8 soundness fixes named in the releases
   of August and September 2026" (`antt/docs/overview.md:100` D).

## 9. Where Yo already does as well or better

| Rattle | Yo |
| --- | --- |
| "An impossible `requires` proves anything", with no warning (`errors.md:22` D; `THREAT_MODEL.md:56` D) | the contract probe reports `contradictory`, the call probe `infeasible` (the manual `:741-752`) |
| "A contract can be too weak and still prove" (`SKILL.md:222` D) | `unspecified` and `trivial` are errors (DoV D11a) |
| "No command prints what a clause resolves to" (`THREAT_MODEL_DETAILS.md:105` D) | a clause is Yo; the evaluator decides it |
| Values that break a goal only when a tactic prints them (`SKILL.md:186` D) | every refuted obligation prints a model (FV `:816-818`) |
| An unproved build: "even safe code can corrupt memory" (`rattle/README.md:42` D) | `verify+` and the runtime mode keep every check (DoV D6) |
| x86-64 Linux (`rattle/README.md:25` D) | every `--target` triple |
| A four- to six-hour bootstrap (`rattle/README.md:55` D) | a seed release (`AGENTS.md`) |
| "Our own proofs peak at about 14 GiB at 12 threads" (`THREAT_MODEL_DETAILS.md:386` D) | a wall-clock guard and a per-query process (FV `:788-807`) |
| A byte-for-byte fixpoint (`rattle/bootstrap/README.md:16` D) | `FIXPOINT_HOLDS` (`scripts/bootstrap/fixpoint_only.sh`) |

## 10. What Rattle could take from Yo

A verdict that says when a contract is void: Yo's contract probe reports an `assumed()` contract no input can
satisfy, where Rattle's author learns of "An impossible `requires`" from a troubleshooting table (`errors.md:22`
D). A cheap screen for a too-weak contract (`trivial`, `unspecified`), where Rattle asks the author to "break
the body on purpose" (`SKILL.md:222` D). A counter-example as a value on every refutation. A checked runtime
mode: Rattle's only fallback, `--unproved`, "makes no guarantees" (`rattle/README.md:42` D).

## 11. Early or thin, and not established

**Early or thin (all D).** The front end "silently miscompiles some programs" (`THREAT_MODEL.md:63`); some valid
functions get "compiler bug" (`REFERENCE.md:525`); "most of it doesn't have functional contracts yet"
(`GUIDE.md:279`); "some safe code" needs a proof by hand (`GUIDE.md:183`); the cache "is what AnTT calls its
weakest part" (`THREAT_MODEL_DETAILS.md:387`); "No person has read it line by line" (`THREAT_MODEL.md:21`);
"expect more" holes (`THREAT_MODEL_DETAILS.md:390`); one target, no package manager, no `mmap` (`GUIDE.md:277-278`);
stack, heap and type-size aborts that no contract rules out (`GUIDE.md:282`).

**Not established.** That any proof checks (nothing was run); real proof times; how often "compiler bug"
fires; what the 4,710 uncaught mutants are; whether a counter-example ever reaches an author in practice.
Documents were read at the depth §13 records and code only where cited; AnTT's Rust was not read beyond three
files.

## 12. Open questions, with recommendations

1. **Does a give-up get its own exit status (RA7)?** *Recommendation:* yes, status 2, and a line that names
   `--rlimit`. A script that cannot tell a budget from a false claim either retries everything or trusts
   nothing; D15 is not touched, since the build still fails.
2. **Is five mutants per changed function affordable on `vc.yo` (RA2)?** *Recommendation:* measure it on the
   first PR that touches `vc.yo` after the gate exists, before the number is fixed in a rule; start with one
   mutant per changed function if a rebuild is the cost unit.
3. **When is a type invariant owed (RA9)?** *Recommendation:* F2 takes the late rule as its starting point
   when it starts, after 0.3, and its fixture set includes the one risk RA9 names: a mutation observed through
   a borrow before the borrow ends.

## 13. Sources

- Rattle `3237c1496bb7566637d2bacf51c67d8c984d4e56` (2026-12-17), read 2026-12-19, only read. Read whole:
  `README.md`, `AGENTS.md`, `rattle/README.md`, `GUIDE.md`, `THREAT_MODEL.md`,
  `rattle/compiler/backend/refinement/README.md`, `rattle/bootstrap/README.md`,
  `rattle/bootstrap/recheck/README.md`, `SKILL.md`, `errors.md`, `antt/README.md`, `x86-model/README.md`. Read in
  the sections cited: `REFERENCE.md`, `THREAT_MODEL_DETAILS.md`, `BY_HAND.md`, `rattle/logic/README.md`,
  `derivation/README.md` (its first 78 lines), `proof-terms/README.md` (its first 38),
  `antt/docs/overview.md`, `soundness-record.md`, `soundness-ledger.md`, `debug-only-checks.md`,
  `rattle/RELATED_WORK.md`. Not read: `rattle/docs/MACROS.md` (headings only), `skills/antt/SKILL.md`,
  `skills/rattle/references/lemmas.md` and `large.md`, `antt/docs/primer*.md` and the rest of `antt/docs`,
  `x86-model/` beyond its README, the code of `antt/` beyond three files, and `rattle/compiler` beyond its
  READMEs.
- Yo `origin/develop` `e32583c442128373a2e3265af0bb54cf857d3893`: `AGENTS.md`, `plans/README.md`,
  `plans/ROADMAP.md`, the plan documents named above in the sections cited (headings only for
  `PROVED_BY_DEFAULT.md` and `THEOREM_PROVING_NEXT.md`), `docs/en-US/FORMAL_VERIFICATION.md`,
  `src/verifier/{driver,encode,terms,vc,z3}.yo` (`driver.yo` at the cited lines), and `src/cli.yo` (grepped).
