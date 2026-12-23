# What Yo could take from Rattle

> **Trued 2026-12-22 (with the 0.3.x plan, against `origin/develop` `3a4b8df9ab`):** Nothing here has landed. §13 Q1 (keep Z3 rather than build a prover) and the reasons given for RA13 and RA14 were reversed the same day by PROOF_KERNEL (K-D1). RA3 (the cache oracle) has no premise without the solver's verdict cache. RA2 (a mutation gate) is on [`ROADMAP`](../ROADMAP.md) as contract strength measured on runs (v0.3.3).

**Status: BACKLOG — research (2026-12-19, audited twice); nothing adopted until the maintainer decides each
item.** Written at the maintainer's request of 2026-12-18: an audit of
[`anthropics/rattle`](https://github.com/anthropics/rattle) "to see if there is anything we could adopt from it,
especially the formal verification aspects." The first audit (GLM-5.4) read Rattle's documents. The second
(Fable 5.2, the same day, at the maintainer's request on taking over the pull request) re-checked every citation
of the first, read AnTT's and Rattle's trees where the first had read their READMEs, counted what a proof costs
there, timed Yo's compile-time evaluator, and answers four questions the maintainer asked (§13). §14 lists what it
corrected. Nothing in `plans/`, `docs/`, `pack/` or `AGENTS.md` had named Rattle (searched, case-insensitively).
Rattle was read at `3237c1496bb7566637d2bacf51c67d8c984d4e56` (published 2026-12-17) in a clone that was only
read; nothing in it was built, run or sourced. Yo was read at `origin/develop`
`e32583c442128373a2e3265af0bb54cf857d3893` by the first audit and at `429ffd0717148f327abc3586547d687813a941bd` by
the second. No program was run through `yo verify` for this document: every "Yo today" claim cites the file and
the line it was read at, or is marked M. Labels: **D** documented (Rattle says it), **I** inferred (from its code
or its git data), **M** measured (counted or run for this document; §15 names how), **A** absent (not found; the
search is named); *Judgment* marks an assessment.

Conventions. Rattle paths are relative to its repository root, and a bare name is Rattle's: `README.md` is its
root; `GUIDE.md`, `REFERENCE.md`, `BY_HAND.md`, `THREAT_MODEL.md` and `THREAT_MODEL_DETAILS.md` are in
`rattle/docs/`; `SKILL.md` is `skills/rattle/SKILL.md` and `errors.md` its `references/errors.md`;
`derivation/README.md` and `proof-terms/README.md` are in `rattle/compiler/proving/`; `overview.md`,
`soundness-record.md`, `soundness-ledger.md` and `primer-tactics.md` are in `antt/docs/`. A Yo line number counts
at `e32583c442`, except in the three files §8 corrects, where it counts after this document's own insertions (and before the
two-line note of 2026-12-19 that [`PROOF_KERNEL.md`](PROOF_KERNEL.md) put at the head of each; TPD was archived
that day and is linked where it now is), and
in what the second audit wrote (§13, §14, RA17 and the paragraphs that name it), where it counts at `429ffd0717`. FV
is
[`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md), DoV [`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md),
TPD [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md), SV
[`SELF_VERIFICATION.md`](SELF_VERIFICATION.md), V104 [`VERDICTS-104.md`](../verdicts/VERDICTS-104.md), and the
manual `docs/en-US/FORMAL_VERIFICATION.md`. DA1–DA7 are the Dafny catalogue's candidates, AV1–AV11 the
Aeneas/Verus one's and LE1–LE8 the Lean one's.

Companions, which this document builds on and does not repeat: [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md)
(the mutation gate, the distrust lane, the claim rules), [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md)
(D2, D6, D7, D12; the planned mutation gate), [`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md)
(D6, D7, D11a, D14, D15), [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) (the non-goals; lemma
scoping), [`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) (T1, T4a),
[`PROVEN_CORE.md`](PROVEN_CORE.md) (the proved core the output is checked against),
[`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) (§3.3, trait laws),
[`DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md) (why no proof assistant),
[`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) (DA3, DA5; its form),
[`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md) (F2, F12),
[`AENEAS_VERUS_ADOPTION_CANDIDATES.md`](AENEAS_VERUS_ADOPTION_CANDIDATES.md) (AV8),
[`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md) (P2, P3),
[`AGENT_ONLY_POSITION.md`](AGENT_ONLY_POSITION.md) (RV-2, RV-3a) and
[`LAZY_TOPLEVEL_BINDINGS.md`](../reference/LAZY_TOPLEVEL_BINDINGS.md) (rule 7).

> **Decided 2026-12-19 (maintainer), after this audit:** Yo will have a prover of its own, a kernel for Lean 4's
> type theory written in Yo, and Z3 leaves the product ([`PROOF_KERNEL.md`](PROOF_KERNEL.md)). That reverses §13's
> Q1 and RA13. Q1's counts stand as that plan's cost estimate and its objections as that plan's risks. Q2, Q3 and
> Q4 stand: the kernel is compiled code, a compile-time function should be pure, and D11a holds, now as contracts
> checked at run time. RA1 to RA4 apply to the walk and, when it exists, to the kernel.

## 0. The verdict in seven sentences

1. **What it is.** A "Rust-like, dependently-typed language" (`README.md:8` D) from Anthropic PBC, published
   2026-12-17 as a "Research preview. Not maintained and not accepting contributions." (`README.md:3` D): one
   parentless commit, 59,151 files. AnTT, its prover, "was written and attacked by one family of models"
   (`antt/docs/overview.md:89` D).
2. **How it verifies.** Without an SMT solver. A contract is a proposition of AnTT, a proof assistant; the
   compiler turns each function's ownership derivation into named goals; a kernel rechecks each proof term; a
   theorem carries MIR's proofs to x86-64 bytes. The front end is trusted (`README.md:38` D).
3. **Maturity.** Large and young. A verified zlib, a ray tracer and an expression compiler; Mathlib translated
   ("over 230,000 theorems", `README.md:52` D). x86-64 Linux only (`rattle/README.md:25` D); the kernel has
   "days of attack behind it, not months" (`antt/docs/overview.md:62` D); 31 false statements accepted since
   August, 8 open (`antt/docs/overview.md:79` D), among 591 wrong yeses (`:75` D).
4. **What Yo lacks is not a verifier feature.** It is an executed distrust programme around a verifier: a threat
   model, planted-fault counts by layer, cache oracles, altered-text sweeps and a public soundness record. Yo has
   planned each (FV `:1821-1836`; SV `:265-301`) and built none. The rest is a few habits of diagnostics.
5. **What it confirms, and the top three.** Yo's direction: a proof assistant does not remove the invariant, and
   a proof takes "twenty runs or more" (`SKILL.md:18`, `:22` D). Top three: RA2 the mutation gate with a
   soundness record; RA1 a threat-model page for `yo verify`; RA3 a cache oracle, warm against cold, over
   `tests/spec`.
6. **What its road costs, counted.** AnTT is 501,743 lines of Rust (`antt/docs/overview.md:99` D), three months
   old. It has no bit-vector reasoning and no tactic does induction (§3). Rattle's verified libraries carry 3 to
   16 lines of specification and proof for each line of code (§3, M).
7. **The four questions (§13).** Yo should not build a prover of its own, and Z3 stays. Compile-time evaluation
   cannot host a prover and has no need to. A compile-time function should be pure as a function, which it is
   not today: a bug is filed. D11a, written specs for every function, stands.

## 1. What had been said before this audit

| Doc | What it says | What this audit adds |
| --- | --- | --- |
| SV `:111-124` | No SMT-contract language has verified its own compiler; "M4 would be a first of its kind" | Rattle's compiler is written in Rattle and its crates are proved in a proof assistant: the backend to a theorem over bytes, the front end free of undefined behavior; "first" is "first for an SMT-checked one" (§8 item 1) |
| SV `:55-60`, TPD `:231` | Semantic preservation "needs a formal semantics of Yo and of C11 in a proof assistant" | Rattle formalizes only its IR and the machine, and trusts its front end: that is `PROVEN_CORE.md`'s split, and Rattle shows its price (§8 item 2) |
| SV `:253` | A proof assistant would not make M4 cheaper: "every loop still needs its invariant, now proved by hand" | The invariant is stated by hand; a tactic closes the easy goals where the proof files ask for one; the lemmas and the other answers are by hand (§8 item 3) |
| LEAN `:294-303` | "~10k lines of kernel under ~400k lines of elaborator and tactics" | AnTT's table counts Lean's kernel at 5,850 lines (20,000 with its runtime) under 219,000, and cites its public record of 8 soundness fixes (§8 item 4) |
| the rest of `plans/` | Nothing: no document names Rattle | §2 and §3 |

## 2. What Rattle is

| Part | What it is | Evidence |
| --- | --- | --- |
| `rattle/` | The language: a compiler written in Rattle, the program logic, the library, examples, tests, docs | `README.md:20` D; `rattle/README.md:75-90` D; 7,643 `.rt` files I |
| `antt/` | "the dependent type theory and proof assistant in which contracts and proofs are written": predicative Cartesian cubical type theory with higher inductive types, a Rust kernel that rechecks each elaborated term, an elaborator, tactics, a library after Lean's, and `mathlib/`, a translation of nearly all of Mathlib | `README.md:21` D; `antt/README.md:7`, `:12`, `:15` D; `README.md:52` D; 19,388 `.antt` and 1,604 `.rs` files in `antt/` (40,533 and 2,037 in the whole repository) M |
| `x86-model/` | A formal model of x86 processors and Linux user processes, written twice (Lean and AnTT), a runner that boots Linux on it, and a small verified compiler | `README.md:22` D; `x86-model/README.md:3-11`, `:57` D |
| `skills/` | Two agent skills in the Agent Skills format, `rattle` and `antt` | `README.md:65` D; `AGENTS.md:3-8` D |

How they relate: `rattle` is not built without the other two. The compiler "is written in Rattle and bootstraps
from AnTT" (`rattle/README.md:11` D): stage 0 is AnTT built by Cargo, stage 1 a compiler that AnTT runs, then
self-hosting up to two O3 builds that "must match stage 4 byte for byte" (`rattle/bootstrap/README.md:9-16` D).
`rattle/antt/lib` and `rattle/antt/port` are symlinks into `antt/` (I: `ls -la rattle/antt`). The backend's
theorem is stated against the x86 model (`rattle/compiler/backend/refinement/README.md:21` D), and a build needs
"the x86 model in `../x86-model`" (`rattle/README.md:55` D). Sizes (I: `find`, `wc`): `rattle/logic` is 1,984
`.antt` files and 386,012 lines; `antt/kernels` (`judge`, `proved`) is 43,925 lines of Rust. Git: one commit, no
parents, 13,271,239 lines added (M: `git show --shortstat`).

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
  (`SKILL.md:22` D). A: no invariant inference for a loop. "A join needs no invariant"
  (`proof-terms/README.md:29` D), and a closure with no clauses "requires what its body needs of its captures
  and arguments, and ensures what its body does" (`derivation/README.md:143` D).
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
  generator are not trusted" (`:29` D). The kernel is 17,238 lines with 8,233 more that hand it its terms, and
  the elaborator is 410,123, all on trust; the whole is 501,743 (`antt/docs/overview.md:49`, `:53`, `:99` D). A
  slow kernel was "verified via Aeneas", and "We have not published the proof itself" (`antt/README.md:69`, `:87`
  D). A fault in the elaborator or a tactic "cannot get an ill-typed term past a sound kernel … but it can
  change which statement is proved" (`antt/docs/overview.md:56` D).
- **Counter-example, limit, unknown.** A failure is an open goal, printed with its facts (`GUIDE.md:147` D). A
  tactic that stops "names the limit, such as the steps, the case splits (600) or their depth (60 …)"
  (`antt/docs/primer-tactics.md:684` D), and "If `grind` stops at its own limit, that says nothing of the goal"
  (`SKILL.md:185` D). Values that break a goal appear only when `grind_qf` or `omega` prints them (`SKILL.md:186`
  D). A limit ends "with exit status 3" where a refusal ends with 1 (`antt/docs/overview.md:32` D). Some valid
  functions get "compiler bug: the proof generated .. doesn't check" (`REFERENCE.md:525` D), and "One of 3,000
  generated functions takes over half of AnTT's step limit, which `rattle` has no option to raise"
  (`REFERENCE.md:528` D).
- **Proofs and tests.** "`#[test]` functions" are verified with the crate (`GUIDE.md:30` D). Yet "a verdict
  doesn't show that a program gets anywhere before it runs out of memory or stack. Only running the verdict's
  own executable does" (`THREAT_MODEL_DETAILS.md:27` D), because "the backend's theorem allows a stack overflow
  at any call" (`THREAT_MODEL.md:15` D). Of the logic's tests, "Most come with a broken twin"
  (`rattle/logic/README.md:88` D).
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
  copy it." (`SKILL.md:17` D), and a wrong field name "lists them all" (`SKILL.md:173` D). Against that, "No
  command prints what a clause resolves to" (`THREAT_MODEL_DETAILS.md:105` D); a misspelled constructor binds a
  variable and "AnTT's warning isn't shown" (`THREAT_MODEL_DETAILS.md:114` D).
- **Proofs and compilation.** "None of these is checked at run time" (`REFERENCE.md:411` D). Contracts are
  proved of MIR, and `IsCompiledFrom` says that every fair run of the executable corresponds to a fair run of
  its MIR (`rattle/compiler/backend/refinement/README.md:3-7` D), for a program without foreign code; with
  foreign code each contract is an axiom and the theorem is about MIR alone (`THREAT_MODEL.md:45` D). An unproved
  build "makes no guarantees … even safe code can corrupt memory" (`rattle/README.md:42` D).

The second audit adds what the first did not read:

- **The automation, sized.** Every tactic is Rust in `antt/crates/antt-tactics` (82,756 lines outside its tests,
  M), and each writes a term that the kernel checks. `grind` (28,990 lines M) "computes each term, joins equal
  terms, solves for the native numbers, and splits" (`primer-tactics.md:623` D), and uses a lemma "forward, at
  each term in sight that fits the first call in its conclusion" (`:663` D): congruence closure, linear
  arithmetic, case splits and trigger-style instantiation, the architecture of an SMT solver without its
  theories. `omega` (7,843 lines, and 2,894 of simplex, M) is linear arithmetic over ℕ, in which a product of
  two non-numerals is an atom (`:585-589` D). `cc` (5,539 lines M) is congruence closure and "gives up at
  numerals from some 850 up" (`:502` D). "No tactic does induction" (`skills/antt/SKILL.md:69` D). A: no
  bit-vector procedure, bit-blasting or SAT solver (grepped the tactics, `antt/docs`, `antt/lib` and both
  skills). A machine word is a natural number with a bound, and `a & b`, `x << k`, `x >> k`, `!x` on a `u32` read
  as "`bit_and a b`, `x * 2 ^ k % 2 ^ 32`, `x / 2 ^ k`, `2 ^ 32 - 1 - x`" (`SKILL.md:155` D), proved through
  lemma sets. The tactics have "hours of attack behind them, and don't find all that earlier versions did"
  (`antt/docs/overview.md:63` D).
- **No tactic is written in AnTT.** "Absent by design: … tactic scripts, macros and reflection", and "Absent: …
  tactics written in AnTT" (`antt/docs/overview.md:37-38` D). "There is no language of proof scripts"; a tactic's
  call "goes by its goal, its context and its list alone … and no state passes between calls"
  (`primer-tactics.md:6-7` D). What is written in AnTT is a set of solvers, `ring`, `linarith` and their like,
  10,844 lines in `antt/lib/solver` (M): "Each solver reads its goal by `reify`, runs a test on what was read,
  and is proved sound once" (`antt/lib/README.md:232` D). The kernel runs that test, as bytecode
  (`antt/docs/overview.md:33` D).
- **What a proof costs (M).** Physical lines by folder (`src/` against `specs/`, and `proofs/` with `lemmas/`),
  outside `tests/`, symbolic links not followed:

  | Crate | Code | Specs | Proofs | (Specs + proofs) : code |
  | --- | --- | --- | --- | --- |
  | `rattle/tests/programs/vec/vec`, the README's `Vec` | 125 | 82 | 1,939 | 16.2 |
  | `rattle/library/heap`, the allocator | 3,462 | 2,558 | 33,779 | 10.5 |
  | `rattle/library/alloc` | 3,289 | 3,321 | 18,100 | 6.5 |
  | `rattle/library/core` | 41,114 | 35,842 | 146,198 | 4.4 |
  | `rattle/library/std` | 41,372 | 15,015 | 133,157 | 3.6 |
  | `rattle/examples/zlib` | 5,629 | 6,506 | 13,470 | 3.5 |
  | `rattle/examples/ray_tracer` | 9,367 | 8,525 | 19,426 | 3.0 |
  | `rattle/compiler/mir` | 4,037 | 2,537 | 7,546 | 2.5 |
  | `rattle/compiler/borrowck` | 28,114 | 3,433 | 17,210 | 0.73 |
  | `rattle/compiler/typeck` | 26,133 | 945 | 8,248 | 0.35 |

  The compiler's front end is low because it is proved "mostly safety" (`THREAT_MODEL_DETAILS.md:50` D). One
  function in full: `Node::sum` (`rattle/tests/programs/vec/app/src/main.rt:39-51`), a 13-line `while` that sums
  a node's children, has a two-field invariant record and nine goals, each answered by hand
  (`proofs/Nodes.antt:58-88`), with a helper lemma: about 120 lines of AnTT. At the easy end, `count_above`
  needs a two-conjunct invariant and "The default tactic proves each goal" (`REFERENCE.md:363-378` D); half of
  that invariant is there "to show that `count` doesn't overflow". Proofs follow the code's shape: "Edits rename
  goals, so prove once the design holds still", and "Redoing proofs after a change of design is the largest
  avoidable cost" (`skills/rattle/references/large.md:6`, `:3` D).
- **What a function owes with no contract.** "The function has no undefined behavior and does no IO except
  through its arguments or a static, but it may panic or never return" (`GUIDE.md:90` D). No rule requires an
  `ensures` (A: `GUIDE.md`, `REFERENCE.md` and `SKILL.md` read whole). Under `#![dialect(Rust)]` overflows and
  indices panic, and Rattle proves a function "safe without any contracts or handwritten proofs" (`GUIDE.md:37`
  D). Yet a
  written `ensures` is common, because "a caller never sees a body" (`SKILL.md:19` D). By a scan of the clause
  lines between a signature and its body (M, rough to about ten points): `core` 59% of its functions and 82% of
  its `pub` ones, `alloc` 49% and 85%, `std` 37% and 56%, `zlib` 75%, `borrowck` 70%. Many say little:
  "`sort_by_cached_key` promises only a permutation" (`rattle/library/std/README.md:50` D).
- **Compile-time evaluation is outside the proof.** "What the compiler computes, such as a constant or an
  array's length, is run and not proved. So its calls prove no `requires` and assume no `ensures` … proofs see
  only the final value" (`REFERENCE.md:151` D), and "A constant can also call an unproved function, and the
  verdict doesn't refuse it" (`THREAT_MODEL_DETAILS.md:167` D).
- **Clauses are a second language.** "The text within a clause's braces is an AnTT proposition, and it never
  runs", and "Clauses can't call Rattle functions" (`GUIDE.md:63`, `:67` D), so a specification that is also a
  program is written twice (`rattle/examples/zlib/README.md:12` D). The surface language has no dependent type
  beyond Rust's const parameters (I); the dependency is in the clauses. Rattle's own open question: "How can we
  make contracts legible to human readers that aren't familiar with AnTT?" (`README.md:82` D).

## 4. Yo beside Rattle

| | Rattle | Yo today |
| --- | --- | --- |
| Spec language | AnTT, a second language (`GUIDE.md:63` D) | contracts in Yo itself (the manual `:21`) |
| Discharger | a kernel over proof terms; `grind`, `omega`, `cc`, `rw` (`antt/docs/overview.md:29` D) | Z3, pinned, `:rlimit` budgets (FV D2, D7) |
| Integers in a spec | `ℕ` and `ℤ`; overflow is always an obligation; no bit-vector procedure | exact-width bit-vectors (FV D6); an obligation only under `--elision` (DA3); no `Int` sort (RA17) |
| Proved of | MIR, carried to x86-64 bytes | the evaluated program; the C output is not covered (SV `:55-60`) |
| Trusted | kernel, elaborator, cache, front end, models, driver (`THREAT_MODEL.md:19-27` D) | Z3, the encoder, the walk, the cache, `assumed()` (SV `:265-301`) |
| What is not trusted | the borrow checker, the proof generator, the tactics: a kernel checks their terms | nothing between the source and Z3's answer |
| A function with no written contract | owes safety; an `ensures` is never required (`GUIDE.md:90` D) | `unspecified`, an error by default from S6c (DoV D11a) |
| Specification and proof per line of code | 3 to 16 in its libraries (§3, M) | a clause, and an invariant per loop; a lemma where Z3 needs the induction |
| Reach | safe and unsafe code, threads, the heap, to machine code | 4.7% of the std functions the walk enters are inside the subset (V104 `:36`) |
| Compile-time evaluation | run, not proved (`REFERENCE.md:151` D) | folds the ground obligations; cannot decide one about a runtime value |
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
| RA2 | The mutation gate, with a per-layer soundness record | `antt/docs/overview.md:62` D | **Adopt** | M | FV `:1821`; SV `:279` | now |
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
| RA13 | Contracts in a proof assistant; a prover of Yo's own | `README.md:26` D | **Reject** (§13 Q1) | — | TPD `:118-124` | — |
| RA14 | A verdict rechecked with the prover alone | `rattle/bootstrap/recheck/README.md:3` D | **Reject** | — | SV `:258` | — |
| RA15 | Agent skills shipped in the repository | `README.md:65` D | **Reject** | — | `tests/cli-cases/skills-removed` | — |
| RA16 | Trait laws owed by a handwritten `impl` | `GUIDE.md:266` D | **Study** | S to measure | `SPEC_AND_PROOF.md` §3.3 | — |
| RA17 | Mathematical integers in a clause | `GUIDE.md:71` D; `SKILL.md:155` D | **Study** (it is TPD's E3) | M | TPD `:93-96`; FV D6 | with E3 |

### RA1 A threat-model page for `yo verify`

**Rattle.** One page states "What a verified build guarantees" and then what is trusted, one line per part
(`THREAT_MODEL.md:7-29` D); a second page gives each part a "what a bug there could do" column
(`THREAT_MODEL_DETAILS.md:204-220` D), a list of what "says less than their names may suggest" (`:54` D) and the
holes (`THREAT_MODEL.md:51-59` D).

**Yo today.** The manual covers what a proof rests on for `assumed()` only (the manual `:735-777`); SV covers
seed and tree parity, the mutation gate and the distrust lane (SV `:265-301`). A: no page lists Z3, `encode.yo`,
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

**Yo today.** The gate is planned with its oracle rules (FV `:1821-1836`) and is SV's third leg (SV `:279-288`);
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

**What the score did not buy (second audit).** The sentence that gives the counts goes on: the suite "still
missed the twelve wrong yeses that attacks and readings then drew from its drafts, and five from the trunk, four
of them proofs of ⊥" (`antt/docs/overview.md:62` D), and the record's kernel rows are of the old kernel
(`antt/docs/soundness-record.md:745` D). A mutation score is a floor under the corpus. What found AnTT's real
holes was attack: "Nearly all rows were found by AI agents" (`antt/docs/soundness-record.md:4` D). So RA2's
record keeps a second column, the wrong verdicts found by any means since the gate began, and the distrust lane
(SV `:290-301`) stays the cheaper leg.

**Verdict: adopt, M. Confidence 85%.** Enforcement: `scripts/verify-mutation-gate.sh`, a committed score under
the re-derived-numbers rule, one `tests/internal` file per layer.

### RA3 A cache oracle: warm equals cold

**Rattle.** "For a verdict of record, use an empty cache folder of its own … or `--no-cache`: stale yeses over a
kept cache are known" (`antt/docs/overview.md:58` D); of 31 false statements, 21 came "over the cache" (`:79`
D); "cache oracles: 627 + 212 scenarios, 0 failures … 13,144 warm checks" (`antt/docs/soundness-record.md:757`
D). I: `antt/crates/antt/tests/cli_twin_cache.rs:8` holds a cached report "to a report without" after each of a
row of edits (test at `:103`).

**Yo today.** `--no-cache` exists (`src/verifier/driver.yo:70-71`) and only conclusive verdicts are cached
(`:455-463`). The cache has tests of where it lives and what keys it: five cli-cases
(`tests/cli-cases/cache-gc-verify-cache`, `verify-cache-dir-override`,
`verify-cache-lands-in-the-project-yo-out`, `verify-cache-outside-a-project-is-global`,
`verify-self-test-never-reads-the-cache`) and `tests/internal/verifier-cache-keys.test.yo`; and
`scripts/verify-overhead-g3.sh` runs `src` cold, warm and after an edit, comparing cost and exit status. A:
nothing runs `tests/spec` warm and cold and compares the verdicts.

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

**Rattle.** A precedent in part. The checker's own limits on steps and memory "as a rule end with exit status
3", but "a tactic that passes its own count, or lacks an instance that met a limit, refuses with 1"
(`antt/docs/overview.md:32` D): the give-up nearest to a Z3 budget, a tactic's, exits as a refusal does. At the
memory limit "antt ends at once with exit status 3" (`antt/docs/tooling.md:374` D); a stopped tactic "names the
limit" (`antt/docs/primer-tactics.md:684` D). "The error names the option that raises the limit"
(`REFERENCE.md:452` D) is said of macro, constant and impl-search limits; a proof's step limit is one "which
`rattle` has no option to raise" (`REFERENCE.md:528` D). The proposal below stands on its own merits.

**Yo today.** `Unproven(reason)` (`src/verifier/driver.yo:110-111`), "non-zero exit if anything fails" (the
manual `:11`), one retry at 20× (the manual `:1484-1488`). A: no exit status separates a give-up from a
refutation (grepped `src/cli.yo` for an exit-code table). The `UNPROVEN` line already prints the budget, as
`unknown: rlimit exhausted (<used> of <budget>)` (`src/verifier/driver.yo:489`); it does not name `--rlimit`,
which the manual's table does (the manual `:1516`).

**Proposal.** `yo verify` exits 2 when every failure is a give-up and 1 on a refutation; an rlimit `unproven`
names `--rlimit` beside the budget it prints.

**What a model writes:** nothing new. One that meets exit status 2 raises `--rlimit` or splits the obligation;
one that meets 1 fixes the contract or the code.

**Cost and risk.** S. D13's rule is unchanged: the build still fails on a give-up. The risk is a script that tests for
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

**Beside RV-3a (second audit).** "Break the body on purpose" is RV-3a's contract mutant done by hand
([`AGENT_ONLY_POSITION.md`](AGENT_ONLY_POSITION.md) `:111`): Rattle has the instruction and no tool. The sentence
goes in the pack now; RV-3a is its mechanical form inside the subset and RV-2 outside it.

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
  ([`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md) P2). TPD's non-goals bind (TPD `:118-124`). §13
  Q1 gives the whole argument, with the counts: what AnTT cost, what it cannot decide, what its authors pay per
  line, and where Yo's gap is instead.
- **RA14, reject.** `recheck.sh` checks a verdict "again with only AnTT, and then has the small backend compile
  the MIR" (`rattle/bootstrap/recheck/README.md:3` D); a second kernel joins only under `KERNEL=both`.
  Certificates are parked (SV `:258`), and compiler-trusting procedures stay out of the trusted path (TPD
  `:121`).
- **RA15, reject.** The skills are shipped in the repository (`README.md:65` D). Yo deleted `yo skills`
  (`tests/cli-cases/skills-removed`); the content of Rattle's error table (`errors.md:5` D) is already the
  manual's (the manual `:1509-1520`).
- **RA16, study.** "A handwritten `PartialEq` or `Ord` impl has to prove that it's lawful" (`GUIDE.md:266` D).
  A law can already be stated ([`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) §3.3). What would decide:
  how many handwritten `Ord` and `Eq` impls in `std/` a verified caller relies on.

### RA17 Mathematical integers in a clause

**Rattle.** "a `u8` is a natural number and a `Vec` is a list" (`GUIDE.md:71` D). A whole verified tree, the
libraries of §3's table and a zlib with AVX-512, is proved with no bit-vector procedure at all: a bitwise
operator reads as arithmetic on ℕ (`SKILL.md:155` D), `omega` decides the linear part, and lemma sets carry the
bits. The price is in the clauses: `a - b` on ℕ stops at 0, with "no error, and a verdict for wrong code" where
an author forgets it (`errors.md:22` D).

**Yo today.** Exact-width bit-vectors (FV D6), with no `Int` sort in the term language (`src/verifier/terms.yo`).
TPD measured the cost: nonlinear bit-vector goals stay `unknown` after about 44 s, and "The same goals over `Int`
are `unsat` in 0.01–0.12 s" (TPD `:35`). E3, an integer-lifted isolated assertion, is fifth on TPD's path (TPD
`:93-96`).

**What would decide:** the share of `unproven` in std's sweep (V104's v0.3.1 to v0.3.2) whose obligation is
nonlinear or mixes arithmetic with bits. Above a tenth, E3 moves ahead of E2.

**What a model writes:** nothing new until E3; then `assert_int(...)` where an arithmetic fact is needed.

**Cost and risk.** M, as E3 is. D6 is not reopened: a proof stays about the program that runs. The risk is
Rattle's own, a clause that reads as machine arithmetic and means something else; E3's in-range obligations are
what prevent it.

**Verdict: study, as evidence for E3. Confidence 70%.** Enforcement: E3's fixtures.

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
6. **RA5, RA11, RA9, RA10, RA17.** RA5 and RA11 wait for T1 and AV8; RA9 waits for 0.3; RA10 waits for T4a's
   counts; RA17 waits for the sweep's count.

None of RA1 to RA17 is adopted by this document. Each is the maintainer's decision. §13's answers adopt nothing
either: three keep a standing decision, and the fourth is a question doc awaiting a verdict.

## 8. Corrections to the record

1. **SV `:111-124`, the precedents.** It named CompCert and CakeML "in Coq and HOL4, not in themselves".
   Rattle is a contract language whose compiler is written in itself and whose crates are proved: "Each crate
   of `compiler/` has contracts and a theorem, like any library, except for `pruning_selected`, `listing`, many
   tests and their harness. No module of those proved crates is left unproved, outside a test"
   (`THREAT_MODEL_DETAILS.md:46` D). What is proved differs by part, and the first audit's "proved … to a
   theorem over bytes" was true of the backend alone. The backend's source meets a refinement theorem to bytes
   (`rattle/compiler/backend/refinement/README.md:3` D). "The front end, the prover and the command line are
   proved to have no undefined behavior", and none of their contracts "relates source to MIR, or a contract to
   its statement" (`THREAT_MODEL_DETAILS.md:50` D). "Builds with no verdict aren't covered. That includes … the
   steps that build the compiler itself" (`:49` D), and "Theorems about Rattle's compiler do not strictly carry
   over to the `rattle` executable" (`README.md:73` D). "No SMT-contract language has verified its own
   compiler" stands; "M4 would be a first of its kind" now reads "the first for an SMT-checked one", because
   the front end's claim is M4's class of claim; a dated note records the precedent and its parts (SV
   `:137-146`).
2. **SV `:55-60` and TPD `:231`.** "It needs a formal semantics of Yo and of C11 in a proof assistant." Rattle
   formalizes only its IR and the machine and says so: "Because the surface language does not currently have
   defined semantics, the frontend's compilation of Rattle source to MIR is trusted" (`README.md:38` D).
   `PROVEN_CORE.md`'s "Core Yo" is that split already; both places now record Rattle as its precedent and its
   price, a machine model that is "tested, not proved" (`README.md:74` D).
3. **SV `:253`.** "Every loop still needs its invariant, now proved by hand." In Rattle the invariant is stated
   by hand (`GUIDE.md:181` D). "No tactic runs unless `proofs/` asks for one" (`derivation/README.md:61` D); a
   crate's default tactic, `grind_qf` and then `grind`, is then tried on each goal, and it "doesn't find a
   loop's invariant, unfold an `unfoldable` spec or prove an impl's law" (`:76` D). By hand are the lemmas,
   because "Tactics do no induction" (`SKILL.md:177` D), and every goal the tactic leaves: all nine of
   `Node::sum`'s (§3). The conclusion stands and is now counted, at 3 to 16 lines per line of code; "proved by
   hand" overstated only the easy goals, and the row says so.
4. **[`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md) `:294-303`.** "~10k lines of kernel under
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
| "Our own proofs peak at about 14 GiB at 12 threads" (`THREAT_MODEL_DETAILS.md:386` D) | a wall-clock guard and "One fresh Z3 process per function" (FV `:788-807`) |
| A clause is AnTT, a second language, and one that is also a program is written twice (`GUIDE.md:63`, `:67` D) | a clause is Yo |
| 3 to 16 lines of specification and proof per line of library code (§3, M) | a clause, an invariant per loop, a lemma where induction is needed |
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
weakest part" (`THREAT_MODEL_DETAILS.md:387`); of the main kernel, "No person has read it line by line"
(`antt/docs/overview.md:62`);
"expect more" holes (`THREAT_MODEL_DETAILS.md:390`); one target, no package manager, no `mmap` (`GUIDE.md:277-278`);
stack, heap and type-size aborts that no contract rules out (`GUIDE.md:282`).

**Not established.** That any proof checks (nothing was run: a build needs a pinned nightly toolchain, 15 to 18
minutes and 9 GiB for AnTT alone, and four to six hours for Rattle, and no conclusion here rests on a run); real
proof times; how often "compiler bug" fires; what the 2,371 uncaught mutants are; whether a counter-example ever
reaches an author in practice; how many of Rattle's proof lines a model wrote in how many attempts. No function
was written in both languages and proved in both: §13's comparison of cost rests on Rattle's line counts and on
the evaluations TPD cites, not on a paired run. Documents were read at the depth §15 records and code where
cited; AnTT's Rust was sized and grepped, and read in its documents' words.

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

## 13. The four questions of 2026-12-19

The maintainer asked, on reading the first audit: should Yo "go the same approach building a theorem prover like
AnTT … and get rid of Z3"; could that prover be implemented "in the Yo's comptime context"; if so, should
comptime become "purely functional without side effects"; and "if all these is possible", should every function
still be made to carry a spec. The answers, each with what it rests on and what would change it. None adopts
anything: the first, second and fourth keep a standing decision, and the third is filed as a question doc.

| | Question | Answer | Confidence |
| --- | --- | --- | --- |
| Q1 | A prover of Yo's own, without Z3 | **No.** Z3 stays behind the SMT-LIB boundary; TPD's non-goal stands | 90% |
| Q2 | A prover inside compile-time evaluation | **No, and none is needed.** A prover written in Yo is compiled, as `src/verifier/` is | 90% |
| Q3 | Purely functional comptime | **Pure as a function, yes; functional in style, no.** It is not pure today, and a bug is filed | 80% |
| Q4 | Still a spec for every function (D11a) | **Yes.** Rattle's numbers argue for it under Z3 and against it under a kernel | 70% |

### Q1. Should Yo build a prover like AnTT and drop Z3?

> **Reversed 2026-12-19 by the maintainer** ([`PROOF_KERNEL.md`](PROOF_KERNEL.md)). The answer below is kept as
> delivered. The decision differs from what this answer weighed in one way that matters: the kernel is for Lean
> 4's theory, which has other checkers of the same input and a public suite of invalid proofs, and not for a new
> one, which is what AnTT's record of wrong yeses measures.

**No.** TPD's non-goal, "A self-hosted prover stays a non-goal" (TPD `:123`), and the roadmap's, "A self-hosted
prover: SMT solvers are the backend" (`plans/ROADMAP.md:105`), stand. Five findings, in the order of their
weight.

1. **The discharger is not what limits Yo's verifier.** Of the 2,135 functions of `std/` that the walk enters,
   2,035 are outside the subset before any query is sent, 95.3% (V104 `:36`, measured 2026-12-09). The first
   obstacle is "a parameter type the encoder does not know: 1,578. A callee with no contract: 375" (V104 `:38`).
   A new prover moves none of these. Rattle's reach over unsafe code, the heap and threads does not come from
   having no SMT solver. It comes from a program logic, 386,012 lines of AnTT in `rattle/logic` (§2), in which
   ownership is proved by rule: "Rules handle ownership, and authors handle values" (`derivation/README.md:7`
   D).
2. **What AnTT cost.** 501,743 lines of Rust, of which the elaborator is 410,123 and its tactics some 82,756
   (§3), written in three months by models, with runs sized for "a machine of 64 vCPU / 256–320 GiB RAM"
   (`antt/docs/parallelism.md:11` D), and attacked each night with "some 270,000 altered texts and 280,000
   values" (`antt/docs/overview.md:73` D). Its record after that effort: 591 wrong yeses, 31 false statements checked, 8
   open; "both kernels and the elaborator's core are days old" (`:89` D). Yo's whole verifier is 16,968 lines
   (`wc -l src/verifier/*.yo`, M), and its tie to Z3 is `encode.yo` and `z3.yo`, 1,935 of them.
3. **What it does not decide.** Yo's encoder emits bit-vectors, sequences, arrays, datatypes and quantifiers
   under `(set-logic ALL)` (`src/verifier/encode.yo:56-117`, `:260-302`, `:785-799`). AnTT has a procedure for
   none of the first three (§3): its 45,000 lines of `grind`, `omega` and `cc` are congruence, linear arithmetic
   on ℕ and case splits. To drop Z3, Yo would write those theories itself or first re-decide FV D6. Lean's road
   to its own `omega` and `grind` took "years of release engineering. That is the price list of the road Yo
   declines" ([`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md) `:284-290`).
4. **What its authors pay.** 3 to 16 lines of specification and proof per line of library code, and nine
   hand-written answers for a 13-line loop (§3, M). An agent is told to "expect twenty runs or more"
   (`SKILL.md:22` D). The evaluations TPD cites point the same way: on the same specifications, Dafny 82.2%,
   Verus 44.3%, Lean 26.8% (TPD §3). *Judgment:* the two measures are not one experiment (§11), but both say
   that what Z3 does unasked is the larger part of a proof's text.
5. **What a kernel buys, and what stays on trust.** The search is no longer trusted: "The borrow checker and
   proof generator are not trusted, since AnTT checks their output" (`THREAT_MODEL.md:29` D). That holds because
   the IR's semantics and the program logic are defined in the kernel's own logic. The statement stays on
   trust: a fault in the 410,123 lines "can change which statement is proved" (`antt/docs/overview.md:56` D),
   and "a bug in lowering source to MIR or in reading a contract means that we verify the wrong program or
   statement" (`THREAT_MODEL.md:22` D). Yo's trusted walk, `vc.yo`'s 12,038 lines, is the same kind of risk at a
   thirtieth of the size. A proof term is also no promise of a stable proof: "a tactic's choice moved with
   spelling, order, the cache or an option" 148 times, 78 of them open (`antt/docs/overview.md:82` D). The way
   to stop trusting Yo's walk is not a prover. It is a semantics to check the walk against, which is
   [`PROVEN_CORE.md`](PROVEN_CORE.md).

**What Yo keeps from that road.** (a) The boundary: `encode.yo` writes standard SMT-LIB 2, so cvc5 as a CI
oracle (FV D2) and any later solver stand behind 846 lines. (b) The parked certificate checker, "Z3 proof logs +
a small independent checker, itself written and verified in Yo"
([`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) `:306`), now has a precedent for its shape in
`antt/lib/solver`: a solver written in the language, "proved sound once", and run by the checker
(`antt/lib/README.md:232` D). (c) RA17, the integers. (d) RA1 to RA4: a threat model and counted nets are what
Rattle has around its prover and Yo lacks around Z3.

**What would change it.** LEAN's triggers, unchanged: "pin unavailability on a target, licensing, or a measured
determinism/cost cliff" (`:284-290`). And one more: once the subset covers half of `std/`, if most of what ends
`unproven` is of a kind that congruence and linear arithmetic decide, a small in-tree pass in front of Z3 is
worth a measurement. That would be a pass, and Z3 would stay.

### Q2. Could the prover be implemented in Yo's comptime?

There are three readings of the question, and the answer differs.

| Reading | Answer |
| --- | --- |
| A prover written in Yo | Yes, and it exists: `src/verifier/` is Yo, compiled to native code with the compiler. Comptime plays no part |
| A prover run by compile-time evaluation, as a library | No: the evaluator is about a million times too slow, has no heap collections, and cannot be handed a goal |
| Compile-time evaluation as the proof checker itself | No: it checks instances, and a proof is about every instance |

**Run by CTFE.** Measured (M) with `yo 0.2.89` on this document's 32-core box, `yo check` of one file:

| Compile-time work | Wall time | Per step |
| --- | --- | --- |
| a file with an empty `main` | 1.6 s | |
| `fib(8)` through `comptime_fn`, 67 calls | 3.0 s | 20 ms a call |
| `fib(12)`, 465 calls | 8.6 s | 15 ms a call |
| `fib(14)`, 1,219 calls | 33.8 s, 600 MB | 26 ms a call |
| `fib(16)`, 3,193 calls | over 120 s (stopped) | |
| a `while` of two assignments, 10 turns | 2.7 s | |
| the same, 1,000 turns | 4.0 s | 1.2 ms a turn |
| the same, 9,000 turns | 23.2 s | 2.3 ms a turn |
| the same, 20,000 turns | refused at the cap of 10,000 | |

*Judgment:* compiled code runs a turn of such a loop in about a nanosecond, so the gap is about six orders of
magnitude. The evaluator re-evaluates the AST and has no bytecode; a compile-time loop stops at 10,000 turns
(`src/evaluator/exprs/while.yo:59`); it "refuses to build" an `ArrayList`, a `String` or a `HashMap`
(`issues/2026-11-08-value-collections-that-own-heap-memory-derive-comptime.md`); recursion has no bound
(`issues/2026-12-02-unbounded-compile-time-function-recursion-hangs-yo-check.md`); and one path accepts a false
`comptime_assert`
(`issues/2026-11-22-a-comptime-assert-over-a-promoted-call-in-a-function-body-accepts-a-false-condition.md`). A
goal cannot reach such a library as a value: "no value becomes code"
([`REMOVE_MACROS.md`](../reference/REMOVE_MACROS.md) `:235`), and code does not become a value either. AnTT's
kernel, which is built to compute, runs "long computations as bytecode" and its bootstrap step is allowed
400,000,000,000 steps (`rattle/bootstrap/modules.sh:25` I). Even so AnTT has no tactic written in AnTT (§3): its
tactics are compiled Rust, and what runs in the kernel is a set of solvers proved sound beforehand.

**As the checker.** Compile-time evaluation computes with values that are known. A generic function's body is
checked when it is called, per instance (`AGENTS.md`, "A parameter is bound in three places"), so a function over
a compile-time `n` is checked for the `n` it is called with and no other. A proof of a property for every `n`
needs the body normalized with `n` free and two open terms compared, and that is "definitional equality,
normalization, and universes in the core", the permanent non-goal of
[`DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md) (`:29-31`). CTFE "cannot discharge an
obligation about a runtime value" ([`LOGIC_PROGRAMMING_ADOPTION_CANDIDATES.md`](../archive/LOGIC_PROGRAMMING_ADOPTION_CANDIDATES.md)
`:484-486`), and counting it as proof is LEAN's P3, "already rejected by design"
([`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md) `:307-314`).

**Rattle keeps the two apart as well.** It has a kernel that computes, and its language's compile-time evaluation
is still outside every proof: "run and not proved" (`REFERENCE.md:151` D).

**What comptime does for a proof, and should go on doing.** It folds a ground obligation, with no query, and
LEAN's P3 is the warning against asking more of it: Lean "proved `False` with zero axioms in October 2023 by
leaking nondeterministic IO into compiler-evaluated `decide`"
([`LEAN_ADOPTION_CANDIDATES.md`](../archive/LEAN_ADOPTION_CANDIDATES.md) `:309-310`). If Yo
ever wants a decision procedure of its own, the shape is the parked checker of Q1: a Yo function in `src/` or
`std/`, compiled, proved by `yo verify`, and called by the verifier.

**What would change it.** A bytecode evaluator with a heap would lift the speed objection and the collections
one. The third reading would still stand, so the answer would not change.

### Q3. Should comptime be purely functional, without side effects?

Q2's answer is no, so purity is not owed to a prover. It is owed to three things Yo already relies on: a `::`
definition's value does not depend on statement order (LAZY rule 7); a compile-time call may be remembered by
its function and arguments (`src/evaluator/calls/comptime-fn.yo:5-7`); and the verifier folds ground values.
Each assumes that a compile-time function's result depends on its arguments alone.

**It does not today (M).** With `yo 0.2.89` and with a tree build at `d4a19e69fc` (develop `429ffd0717` merged):

```yo
mut(COUNTER) :: i32(5);
peek :: (fn(comptime(k) : i32) -> comptime(i32))(COUNTER + k);
A :: peek(i32(1));
COUNTER = i32(7);
B :: peek(i32(1));
comptime_print(A);
comptime_print(B);
```

prints 6 and 8: one call, two values. Add `comptime_print(B);` above the assignment and `B` is 6: a definition's
value follows the place of its first use. A compile-time function that assigns `COUNTER` is accepted too, and
every value it touches becomes `<unknown: i32>` with no diagnostic. The manual says that CTFE cannot be used when
"The function accesses mutable global state" (`docs/en-US/CTFE.md:296`); nothing enforces it. Filed:
[`a definition's value follows its first use`](../../issues/2026-12-19-a-definition-that-calls-a-compile-time-function-takes-its-value-from-where-it-is-first-used.md)
(S2).

**The rest is already close to pure.** A compile-time body may reassign its own `mut ::` locals. It reads a file
only through `comptime_read_file`, inside the package root and recorded as a build input
(`docs/en-US/CTFE.md:145-170`). By the manual it does no I/O, no `async` and no call of an external C function
(`docs/en-US/CTFE.md:288-296`). A `logic` function is total and one expression already (E0930), and that is the
one place where purity is a matter of logic.

**Recommendation.** Two rules, and one thing not to do.

1. **A function evaluated at compile time may assign only what its own body declares, and may read a
   module-level binding only if that binding is immutable.** It is a compile error otherwise, which extends LAZY
   rule 7 from runtime globals to `mut ::` bindings. A module-level `mut(x) ::` has no use in `std/` or `src/`
   and two in `tests/`, both tests of the feature (M: `grep -rEn '^mut\([A-Za-z_][A-Za-z0-9_]*\) ::'`), so
   deleting module-level `mut ::` outright is the simpler form of the same rule.
2. **Compile-time evaluation has fuel:** E1106 on call depth, as already ruled in the open issue above.
3. **Do not forbid `mut` and `while` inside a compile-time body.** A local that no caller can see is not a side
   effect. A compile-time dialect without assignment would be a second language to learn and to format, for
   nothing that a caller could observe. Zig, whose model LAZY already follows for statements
   ([`LAZY_TOPLEVEL_BINDINGS.md`](../reference/LAZY_TOPLEVEL_BINDINGS.md) `:73-78`), draws the same line: a
   compile-time `var` is local to the code that declares it.

It is a design decision, so it is a question doc:
[`should a compile-time function be pure`](../../issues/questions/2026-12-19-should-a-compile-time-function-be-pure.md).
It narrows what is accepted, so it belongs before the freeze at v0.2.94 (`plans/ROADMAP.md:31`) or not until
1.0.

**What would change it.** A use of module-level compile-time state that an argument cannot replace. None is in
the tree.

### Q4. Should every function still have to carry a spec?

**Yes. D11a stands as V104 delivered it.** The question's premise, a prover of Yo's own, fails at Q1, so D11a is
judged on Rattle's evidence alone. That evidence cuts both ways, and on balance it supports the rule as long as
Z3 discharges it.

1. **Rattle requires no `ensures`, and its authors write one for most functions anyway.** The floor is safety
   (§3). Above it the share with an `ensures` is 59% of `core`'s functions and 82% of its public ones, 75% of
   zlib's, 70% of the borrow checker's (§3, M), because verification there is modular: "a caller never sees a
   body" (`SKILL.md:19` D). A function that a proved caller needs gets its clause; one that no proved caller
   needs does not. That works where a person chooses the theorem, `main`'s contract. D11a's ground is that
   nobody does: "with no person in the loop … nobody decides case by case where a spec matters" (DoV `:410`).
   Rattle is not evidence against that ground. Its skill tells an agent what to prove and takes the program's
   top contract as given.
2. **The price of a mandate depends on the discharger.** Under Z3 an owed spec costs a clause, and a loop its
   invariant. Under Rattle's regime the same clause is followed by 3 to 16 lines of proof per line of code.
   D11a's 8,541 owing functions (V104 `:31`) with a prover of Yo's own would be the most expensive pair of
   decisions on the table. This is the answer to the question as it was put: what makes "every function is
   specified" affordable is Q1's answer.
3. **Rattle shows the failure D11a admits, and has no tool for it.** "A contract can be too weak and still
   prove" (`SKILL.md:222` D), and "`sort_by_cached_key` promises only a permutation"
   (`rattle/library/std/README.md:50` D). D11a says the same of itself: it does not check "whether a non-trivial
   `ensures` says enough" (DoV `:456`), and "a contract written from the body restates the body" (DoV `:416`).
   Rattle's remedy is a sentence in a skill (RA8). Yo's planned one is mechanical: RV-3a's contract mutants
   inside the subset and RV-2 outside it, where 95% of `std/` is today. V104 already called RV-2 "the most
   valuable unbuilt item"; nothing here ranks it lower.
4. **One datum for V104's later deadline for `src/`.** Where Rattle's authors chose for their own compiler's
   front end, they proved it "mostly safety" (`THREAT_MODEL_DETAILS.md:50` D): `typeck` has 0.35 lines of
   specification and proof per line, against 3.6 to 6.5 in the libraries (§3, M). That is the class of
   `src/`'s 6,451 owing functions. If one of V104's reopen conditions trips, the share of `restated` clauses or
   the share of waivers, expect it there first, and expect the answer V104 already names: the scope comes back
   to exported functions and the helpers a contracted function calls.

**What would change it.** V104's own conditions (`:219-226`), unchanged: first-attempt pass falling by more than
ten points, more than half of the clauses `restated` or `trivial`, or more than about 15% of `std/` ending as
waivers. Rattle adds no condition and trips none.

## 14. What the second audit corrected

Every citation of the first audit was checked again: some 115 of Rattle and 45 of Yo. About 143 were exact or
within three lines. The rest, each corrected in place above:

| Where | The first audit said | The source says |
| --- | --- | --- |
| §8 item 1, and the notes in SV and TPD | Rattle's compiler is "proved … to a theorem over bytes" | Only the backend. The front end, the prover and the command line are proved free of undefined behavior; the shipped binary is made by no verdict (`THREAT_MODEL_DETAILS.md:46-52` D) |
| §8 item 3, and SV's row | invariant goals "are discharged by `grind_qf` and then `grind`" | A tactic runs only where `proofs/` asks, and leaves goals; `Node::sum`'s nine are all by hand (`derivation/README.md:61`, `:76` D) |
| RA7 | limits exit 3, a refusal 1; "The error names the option that raises the limit" | A tactic past its own count "refuses with 1"; the quoted sentence is about macro and constant limits (`antt/docs/overview.md:32`, `REFERENCE.md:452`, `:528` D) |
| RA7, Yo today | the `UNPROVEN` line lacks the budget; "D15 is unchanged" | `src/verifier/driver.yo:489` prints it; the rule is D13's |
| RA3, Yo today | one cache test | five cli-cases, one internal test and a cost script; no warm-against-cold diff of verdicts, which was the claim that mattered |
| RA2 | the mutation counts as the model | the same sentence: the suite "still missed" seventeen wrong yeses, four of them proofs of ⊥ |
| RA14 | "A second kernel rechecks a verdict" | AnTT alone rechecks it; a second kernel only under `KERNEL=both` |
| §2 | 40,533 `.antt` and 2,037 `.rs` files in `antt/`; 13,274,239 lines | those are the repository's counts, `antt/` has 19,388 and 1,604; 13,271,239 |
| §3 | the kernel is 17,238 lines | 17,238 and 8,233 that hand it terms; the whole is 501,743 |
| §3, §11 | two quotes at `errors.md:11` and `THREAT_MODEL.md:21` | they are at `SKILL.md:173` and `antt/docs/overview.md:62` |
| §3 | a crate of 3,000 functions "can exceed a limit"; tests "come with a broken twin" | "One of 3,000 generated functions takes over half"; "Most come with" |
| §9 | "a per-query process" | "One fresh Z3 process per function" (FV `:801`) |
| §11 | "the 4,710 uncaught mutants" | 4,710 were caught, of 7,081; 2,371 were not |

What the first audit did not read, and §3 and §13 now rest on: `antt/docs/primer-tactics.md`,
`skills/antt/SKILL.md`, `antt/lib/README.md` and `antt/lib/solver`, the crates of `antt/` by size, Rattle's
`specs/` and `proofs/` folders by size and one of them line by line, `skills/rattle/references/large.md`,
`rattle/docs/MACROS.md`, `rattle/RELATED_WORK.md` whole, and the rest of `THREAT_MODEL_DETAILS.md`. RA13's three
lines had rejected a proof assistant by a count of lines on trust; §13 Q1 replaces that with the argument.

## 15. Sources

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
- The second audit, 2026-12-19, Yo at `origin/develop` `429ffd0717148f327abc3586547d687813a941bd`. Read whole
  besides the above: `antt/docs/overview.md`, `rattle/docs/THREAT_MODEL.md`, `rattle/bootstrap/README.md`,
  `skills/antt/SKILL.md`, `skills/rattle/references/errors.md`, `lemmas.md` and `large.md`,
  `rattle/docs/MACROS.md`, `rattle/RELATED_WORK.md`, `rattle/docs/GUIDE.md` and `REFERENCE.md`; in the sections
  cited: `antt/docs/primer-tactics.md`, `kernel/judge.md`, `native-extensions.md`, `parallelism.md`,
  `soundness-record.md`, `antt/lib/README.md`, the READMEs of `rattle/library/core` and `std` and of the three
  examples. Yo: V104, DoV §2.4, [`PROVED_BY_DEFAULT.md`](PROVED_BY_DEFAULT.md), TPD whole,
  [`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md), [`PROVEN_CORE.md`](PROVEN_CORE.md),
  [`DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md), `docs/en-US/CTFE.md`,
  `docs/en-US/CAPABILITIES.md`, `src/verifier/encode.yo` and `z3.yo`.
- How the M figures were made. Sizes: `find` and `wc -l` over the clone, physical lines, files under `tests/`
  left out, symbolic links not followed; a crate's `.rs` lines are raw, where AnTT's own table
  (`antt/docs/overview.md:45-53`) counts code without comments and tests. The share of functions with an
  `ensures`: a scan for a clause line between a `fn` signature and its body in non-test `src/*.rt`, rough to
  about ten points. Compile-time timings: `/usr/bin/time yo check FILE` with the seed `yo 0.2.89`, one run each,
  on a 32-core x86-64 Linux box under other load; the recursive case is a `recur` function promoted by
  `comptime_fn` and forced by a `comptime_assert`, the loop a `-> comptime(i32)` function with
  `while(comptime(i < n), …)`. The purity reproducer: `yo check` with `yo 0.2.89` and with the `yo 0.2.90` built
  at `d4a19e69fc`.
