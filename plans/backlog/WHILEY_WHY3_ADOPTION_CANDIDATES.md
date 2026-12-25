# What Yo could take from Whiley and Why3

> **Trued 2026-12-22 (with the 0.3.x plan, against `origin/develop` `3a4b8df9ab`):** WY3 landed (every unproved contract gets the smoke probe). WY4 is decided the other way: assigning a ghost binding is E0929 (row `SPEC_AND_PROOF.ghost-binding-never-assigned`). WY1, WY2 and WY6 lost their premise with the solver; WY1 returns at K6 as a counter-example printed as a test. WH4 (a bounded `forall` runs as a loop) and WH5 (check before prove) are the clause-running and generated-input steps of [`ROADMAP`](../ROADMAP.md), v0.3.1 to v0.3.2. The other candidates are not built.
>
> **Read 2026-12-22 ([`VERDICTS-128`](../verdicts/VERDICTS-128-the-0-3-x-series.md)):** there is no v0.4.x. A slot below written "0.4", "0.4 or later" or "0.5+" is not a release: the item is unscheduled until [`ROADMAP`](../ROADMAP.md) names it, and a slot written "0.3.1" or "0.3.x" is the study's suggestion. The language is never frozen (`AGENTS.never-freeze`): a change that had to land "before the freeze or in 0.4" lands in any release, under the roadmap's rule for a breaking change.

**Status: BACKLOG — research (2026-12-16); nothing adopted until the maintainer decides each item.** Written at
the maintainer's request of 2026-12-16 for a language-lessons study of Whiley and Why3, in the shape of
[`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) and
[`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md). No row of `plans/DECISIONS.tsv` changes: the
study adopts nothing.

**Fact base.** `~/Workspace/Yo-wt/integ-v0290-final` at `92858b5c8` (the v0.2.90 release candidate), read
only. Probes ran `yo verify`, `yo check` and `yo compile` with the binary of `~/Workspace/Yo-wt/integ-v0290-g1`
(`75fb98bd8`, reports `yo 0.2.89`), that tree's `std`, and Z3 5.1.0; the sources are in `/tmp/fable-whiley/`
and are in no repository. Between the two trees `src/verifier/` differs in `driver.yo` only (67 lines, D14
item 2a's `no_fallback` marking), which changes none of the outcomes below. Labels: **measured** (a probe run today), **read** (a tree path or a cited page), *from memory*
(not re-read today), *Judgment* (an assessment). What was and was not readable of the two tools is in §12.

**Rulings respected.** Verification overhead does not gate a feature (maintainer, 2026-12-16;
`DEFAULT_ON_VERIFICATION.D16`). `for` stays and the verifier's coverage of it grows
([`VERDICTS-120`](../verdicts/VERDICTS-120-keep-for.md), [`VERIFIED_FOR_LOOPS`](VERIFIED_FOR_LOOPS.md)). The
language is never frozen (`AGENTS.never-freeze`), so a slot below is an order of work, and where a row says
"before the freeze" (WH1, WY3, WY4) read "soon".

Companions, which this document builds on and does not repeat:
[`DAFNY_ADOPTION_CANDIDATES.md`](DAFNY_ADOPTION_CANDIDATES.md) (DA1 to DA7),
[`FSTAR_ADOPTION_CANDIDATES.md`](../archive/FSTAR_ADOPTION_CANDIDATES.md) (F1 to F15),
[`ADA_SPARK_LESSONS.md`](../archive/ADA_SPARK_LESSONS.md) (SPARK is built on Why3, so its §2 and §3 already carry the
multi-prover verdict and counter-example validation),
[`AENEAS_VERUS_ADOPTION_CANDIDATES.md`](AENEAS_VERUS_ADOPTION_CANDIDATES.md) (AV10, AV11),
[`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) (TPD; E1 to E7, R1 to R5),
[`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) (T1 to T4),
[`DEFAULT_ON_VERIFICATION.md`](DEFAULT_ON_VERIFICATION.md) (D1 to D17),
[`PROVED_BY_DEFAULT.md`](PROVED_BY_DEFAULT.md) (P1 to P8, PD1 to PD9),
[`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) (the vacuity gate, L1 to L9),
[`AGENT_ONLY_POSITION.md`](AGENT_ONLY_POSITION.md) (RV-1 to RV-3),
[`../reference/DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md), and today's gap audit
([`LANGUAGE_FEATURE_CANDIDATES.md`](LANGUAGE_FEATURE_CANDIDATES.md) §8, N1 to N16).

## 0. The verdict in seven sentences

1. **Neither tool has a construct that Yo has no plan for.** Fourteen rows follow (§7). Ten sharpen or
   re-rank a row another catalogue owns, and four are new: the probe gap (WY3), the budget ledger (WY2), ghost
   assignment (WY4) and a type's refinement as an implicit loop invariant (WH3).
2. **Whiley is the nearest precedent for a compiler that verifies as its normal path, and its own record shows
   the cost.** Its standard library's build file turns the compiler's verifier off, gives the Boogie back end a
   wall-clock `timeout=240`, tests with integers from −1 to 1, and leaves one function outside verification.
   Its purpose-built prover verified 83.6% of its own 731 valid tests where Boogie with Z3 verified 96.6%.
3. **Whiley's one distinctive idea is that a type's invariant is a single predicate with four uses:** proved at
   every flow point, asserted at run time, tested by `is`, and used to generate test inputs. Yo's `refine` has
   the first use, on parameters only. A violated refined parameter runs to completion where the same claim as a
   `requires` aborts (**measured**, §6 `p9`), and a refined result or local is read by nothing (`p3`).
4. **Why3's distinctive ideas are about the proof, not the language:** a session that records each proof and
   replays it, a counter-example sorted into "the code is wrong" or "a contract is too weak", a smoke detector
   that negates every proved goal, and a type system for ghost code with three bans.
5. **Yo already exceeds both** on determinism (an `rlimit` against their wall clocks), on proofs that must
   terminate, on what a failed proof costs (a kept run-time check against Whiley's `unsafe`), on the report's
   honesty about `assumed()`, and on the target: C11 with machine integers and ownership, where Whiley's
   integers are unbounded and Why3's C extraction has no arrays, enums or pattern matching (§5).
6. **Two findings should be filed** (§10). A caller is reported `ok` when its proof rests on an unsatisfiable
   contract of a callee the walk cannot enter, the 2026-11-13 `assumed()` bug in the shape S6a makes common
   (S2). And `ghost(mut(g) := e)` is accepted, binds `g` immutably, and the E0917 that follows advises writing
   the `mut` that is already there (S3).
7. **The ranked top five** (§9): the smoke probe for every unproved contract (WY3), classified
   counter-examples (WY1), a refinement that runs where it can (WH1), the budget ledger (WY2), and refinements
   that flow with the implicit loop invariant (WH2, WH3).

## 1. What had been done before this study

| Doc | What it says about Whiley or Why3 | Gap |
| --- | --- | --- |
| every plan, doc, issue and the pack | Whiley is named nowhere (`grep -ri whiley plans docs issues .github pack`: no hit) | The tool was never read |
| [`ADA_SPARK_LESSONS.md`](../archive/ADA_SPARK_LESSONS.md) §2, §3 | SPARK "Why3 + SMT"; one user-facing solver, cvc5 as a CI-only oracle (maintainer, 2026-11-04); counter-example validation by CTFE (§3 item 2); "With one deterministic solver, re-running is the replay" (§6) | Read through SPARK. Sessions, the smoke detector and the ghost rules were not read; the verdicts predate `PROVED_BY_DEFAULT` P7 |
| [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) §5, low-level table | "Why3-style transformations and Meta-F\*" fail the tactic test; Frama-C, SPARK and Creusot listed as Why3 clients | The proof modes are named in §1 and not tabled |
| [`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) §11 | "Why3's transformation and trigger surface (the model for T4's diagnostics)" | One line |
| [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md) :226 | Why3 in the "SMT contracts" family that stays the back end | One line |
| `plans/backlog/FORMAL_VERIFICATION.md` :749, :2141 | An `assert` is assumed after it "(Dafny, SPARK and Why3 do the same)"; "Why3 (SMT-LIB over stdio, solver budgets)" | Two lines |
| [`VERDICTS-92`](../verdicts/VERDICTS-92.md), [`SPEC_AND_PROOF.md`](../reference/SPEC_AND_PROOF.md) :360 | Why3's `lemma`, its `predicate` and its old `logic` keyword, as naming precedents ("From memory") | Names only |
| [`VERDICTS-95`](../verdicts/VERDICTS-95.md) :166 | Why3's `raises` as the standard exceptional postcondition | Superseded by ERRORS_AS_VALUES E-5 |

So: Why3 was known through its clients, and Whiley not at all.

## 2. What the two tools are

| | Whiley | Why3 | Yo today |
| --- | --- | --- | --- |
| Shape | A language designed from scratch for verification (2009 on), "where verification is used routinely and without thought"; the compiler emits WyIL, a JavaScript back end generates code, and verification is the compiler's own prover or, since 2017, a translation to Boogie and Z3. Latest stable release 0.6.1 (2022-06-27) | A platform: WhyML programs and a logic, a VC generator, transformations, drivers to many provers, sessions. The intermediate language of Frama-C WP, SPARK and Creusot | A pass of the compiler over the evaluated program, in-memory terms (`src/verifier/terms.yo`), SMT-LIB to one pinned Z3 (`src/verifier/encode.yo`, `z3.yo`) |
| Integers | `int` "is unbound and can hold any possible integer"; RFC 3 (2017) proposes `int:n` and `uint:n`, whose range is a verification obligation | Mathematical `int`; machine integers are a library (`mach.int`) | Exact-width bitvectors; overflow traps in safe code and is not yet an obligation (`docs/en-US/FORMAL_VERIFICATION.md` §The verifiable subset) |
| Types that carry a predicate | Any type may carry a `where` invariant; it is checked after initialisation and reassignment, and the Boogie translation adds it as a loop invariant for each variable a loop modifies | A record type's `invariant`: "assumed to hold at function entry and must be restored at function exit"; a VC shows the type is inhabited | `refine(T, p)`: assumed at entry and proved at the call, for parameters only (`src/verifier/vc.yo`, `get_func_refined_params`) |
| Loops | `while c where inv`; `for i in 0..|xs|` added by RFC 63 (2019) and `for v in arr` by RFC 85 (2021) | `while` with `invariant` and `variant`; `for v = e1 to e2` with the bounds implicit | `while` with a leading `invariant(...)`; the list `for` owes none; ranges are VF-1 |
| Termination | Not proved: a verified program "may still loop indefinitely" | Optional for programs ("termination can be proved if we wish"), required of ghost code | Optional for programs (FV D12); required of a `lemma` and a recursive `logic` function |
| Ghost code | RFC 11 (2017), a proposal | An effect type system; ghost fields, parameters and results; removed at extraction | `ghost(name := e)` and `ghost(lemma(args))` only (E0929) |
| Lemmas | "Whiley lacks specific support for lemmas" | `lemma` declarations, `let lemma` functions, induction as a transformation or an attribute | `lemma(...)` proved by induction, used by `ghost(lemma(args))` |
| Provers | One: its own, then Boogie with Z3, under a wall-clock limit (10 s online, 60 s in the 2022 evaluation, 240 s for its library) | Many: the default strategies run Z3, Alt-Ergo and CVC4 at 1 s each, then split, then run longer | One, pinned, under `:rlimit 5000000` and `:random-seed 0` |
| A proof that will not go through | `unsafe`: the function "will be ignored during verification"; its specification is still used | Try another prover, split the goal, apply a transformation, or prove it in Coq | Lenient mode keeps the run-time check; at S7 the author writes the check or a lemma (`PROVED_BY_DEFAULT` §4, §6) |
| Counter-examples | The `check` command (QuickCheck for Whiley) gives real ones; a Boogie model is converted by hand in two commands | `--check-ce` runs the candidate and puts it in one of five categories | A model with every refutation, printed as raw bitvectors (`src/verifier/z3.yo:738`) |
| Compiled target | JVM at first, JavaScript today; values are immutable, arrays are copied by value, no ownership | Extraction to OCaml, to C (no `int`, arrays, algebraic types or pattern matching) and to Java | C11 from the language itself |

Two facts shape the verdicts.

**Whiley put the predicate in the type and made every specification executable.** Its quantifiers range over
an integer interval (`all { i in 0..|xs| | … }`), so a clause can always run. That is why one build file can
both verify and test the same specifications, and why `x is nat` is a run-time test. Yo's specification
language is richer (unbounded `forall`, `logic` functions, ghost sequences) and a clause that uses it "cannot
run": `DEFAULT_ON_VERIFICATION` D14 and D17 are the rules for what then stands behind it.

**Why3 assumes the solver will fail and builds for that.** Every proof is a recorded attempt with a prover, a
time and a step count, and the tool's daily job is to say which attempts are obsolete and whether they still
replay. Yo assumed the opposite, one deterministic solver whose answer is a function of the query, and that
stays right until S7, where a give-up fails the build (P7).

## 3. Whiley, by the six questions asked

### 3.1 Verification as the default, and its cost

**Whiley.** The language was built so that verification is part of compiling. In practice it is a switch:
STD.wy's `wy.toml` (read today) holds

```toml
[build.boogie]
timeout=240

[check]
min=-1
max=1
length=2
depth=1

[build.whiley]
source="src/whiley"
target="bin/wyil"
verify=false
```

The compiler's own verifier is off for the project's largest body of code, the Boogie back end does the
proving under `timeout=240` (seconds, going by the tool's other limits), and `check` tests each function on integers from −1 to 1 and arrays of
at most two elements. The 2022 evaluation gives the cost on 731 valid test programs: 17:55 minutes through
Boogie (about 1.5 s a program, 60 s limit) and 18:32 through the native verifier. *Judgment*, from that file
and from a quick start that lists `wy init`, `wy build` and `wy run`: verification did not become the path
`wy build` takes without being asked.

**Yo.** S6a (v0.2.91) makes proving the default for every module with no switch, keeps every run-time check,
and fails only on a refuted written contract or a proof with no fallback. Its cost is measured: 1.887 times
the unverified work on `check ./src`, 52 to 62 ms a cold query, a per-obligation cache whose keys survive line
insertions. *Judgment:* Yo is past the point where Whiley stopped, and the reason is the lenient mode. Whiley
had two states, verified or `verify=false`; Yo has a third in which each function reports where it stands.

**Lesson.** A default that is too expensive gets turned off in the build file, project by project. Yo has no
switch to turn (P1), so the pressure will land on the one valve that remains, the baseline file. RV-1 already
counts it.

### 3.2 Constrained types, against "no runtime dependent types"

**Whiley.** `type nat is (int x) where x >= 0` (*from memory* for the spelling; the encyclopedia entry's
example uses a `nat` type so that the loop variable needs no invariant of its own). The invariant is closed over
the value: it cannot name another variable, so it is a refinement, not a dependent type. It is checked at
initialisation and at each reassignment (and at a return, *from memory*), and it is an implicit invariant of
every loop that assigns the variable. Since the predicate is executable, the same text is a run-time check, the `is` type test
and the filter of the test generator. Two costs are on record: some unnecessary checks remain after the
translator skips unconstrained types, and proving the invariant of a cyclic data structure is among the three
tests that only the native verifier passes.

**Yo.** The position holds without amendment: Whiley's constrained types are Layer 2 of
`DEPENDENT_TYPES_POSITION` (a refinement discharged by the solver), exactly as ATS's indices were. What Yo
lacks is, again, pervasiveness, and here it is **measured**:

| Position of `refine(T, p)` | Whiley | Yo today |
| --- | --- | --- |
| A parameter, caller walked | proved at the call | proved at the call (`refine#N`) |
| A parameter, caller not walked | not applicable: every function is verified or the build is unverified | checked by nothing (`p8`: the caller is `n/a`, the callee `ok`) |
| A parameter, at run time | asserted in a build that checks specifications | not asserted: the violating call returns (`p9`) |
| A result | proved at the return | read by nothing: `ok — no obligations` (`p3`) |
| A local | proved at each assignment; a loop invariant | erased to `T` (`p3`) |
| A field | proved at construction and update | outside the subset (`p3`) |

F1 of the F\* catalogue owns rows four to six and ADA_SPARK §4 item 1 owns row three ("No plan owns that
fix"; the question it asked for is not in `issues/questions/`). WH1 to WH3 are what Whiley adds to them.

### 3.3 Loop invariants and `where` clauses

**Whiley.** A loop's `where` clauses are its invariant; several are a conjunction. The 2015 design paper calls
having to write `i >= 0` frustrating and names static analysis as the remedy (a search summary, §12). The
verifier knows a variable the loop does not assign keeps its value, and through the Boogie translation that a
modified variable keeps its type's invariant; a fact such as an array's length is not preserved automatically.
Whiley began with `while` only and added `for` twice, in 2019 and 2021, because iterating over arrays is "a
fundamental and common objective" that "must be done using a `while` loop".

**Yo.** The same rule (havoc what the body assigns, keep the rest; `docs/en-US/FORMAL_VERIFICATION.md` §Loop
invariants) with three advantages that are already built: `usize` gives `i >= 0` with no clause, a list `for`
owes no invariant at all and carries `produced(xs)`, and E0911 freezes the list a `for` walks, which is the
length fact Whiley's translation loses. A `while` with no invariant is still a subset error (**measured**,
`p6`; DA1 is not landed).

**Lesson.** Whiley's history is a second, independent argument for VERDICTS-120: a verification language that
started from `while` alone added `for` when its users wrote real loops. And the type invariant as an implicit
loop invariant (WH3) is the cheapest invariant inference there is: it needs F1(a) and no analysis.

### 3.4 Mandatory specifications, for users

**Whiley.** For its library the rule is the one D11a states: new code must be fully specified and pass
verification, and CI is to "ensure it is verified on every commit". Reaching that was a hand sweep its author calls "quite a
laborious task", "largely completed" in October 2021. There is no baseline file and no ratchet: the sweep was
finished or it was not.

**Yo.** D11a has what Whiley lacked: a baseline that may only shrink, the `trivial` and `restated` probes so
that an empty `ensures` does not count, and the schedule (std by v0.3.2, `src/` by v0.4.0). VERDICTS-104
measured the sweep's size before deciding it. *Judgment:* nothing to take, and one thing to expect. Whiley's
mandatory rule held because its library is small and one person swept it. Yo's 8,541 functions will be swept
by agents, and the Whiley record has no evidence about that at all; PD6's eval is the only source.

### 3.5 Automation failures, timeouts and brittleness

**Whiley.** This is the richest part of the record (JAR 2022, read today):

- The purpose-built prover "remains relatively immature compared with Boogie/Z3": 83.6% of the valid tests
  against 96.6%.
- The Boogie flag `-useArrayTheory` moves the count from 665 to 706 of 731, and makes one test take "4.5
  minutes to report 5 unverifiable proof obligations" that it reports in under a second without the flag.
- Moving Z3 from 4.8.9 to 4.8.10 solved most of the index proofs that did not terminate in the Game of Life
  study. Four of the seven tests only the native verifier passed pass with a later Boogie and Z3.
- Hints were found by trial: redundant constraints that make an array index plainly in bounds, and one index
  parameter in place of two coordinates.
- A recursive predicate can make the verifier unroll it without end, typically when the condition being
  checked is false: DA2's unbounded unfolding, seen from another tool.
- "Understanding why Boogie/Z3 cannot verify a particular program" still needs expertise, and translating
  counter-example models back to Whiley is future work.
- The valve is `unsafe`, used on the library's `copy` because Boogie "cannot verify this without additional
  help".

**Yo.** Each has an answer already decided: a deterministic budget instead of a wall clock (FV D7), no
self-built prover (ROADMAP non-goals), a pin bump as a migration (TPD R5), the `brittle` count at a quarter of
the budget (`PROVED_BY_DEFAULT` §6 item 4), and no trusted valve off an unsafe function (P6). The valve that remains is a check
the author writes in the code, which keeps running.

**Lesson.** Whiley's brittleness was discovered one Z3 release at a time, by a failing case study. Nothing in
its tooling compared two solver versions over the whole corpus. That is the argument for WY2.

### 3.6 Compilation to low-level targets

**Whiley.** The specified language has unbounded integers and value-semantic arrays and records, and its
references have lifetimes and no ownership. It ran on the JVM, and generates JavaScript now. The
work towards embedded targets is research: an integer range analysis that reads loop and type invariants
(2015), and RFC 3, which gives up on that route because "the range analysis process is hard to state clearly"
and proposes explicit `int:n` types whose range is proved. To simplify the language its authors also
**deleted** features: first-class strings and characters, sets, dictionaries and resizable lists, and `real`.

**Yo.** The inverse design on each point: machine integers in the language, one owner per value with no
collector, and a subset that grows by weak encodings and `runtime-checked` functions instead of by deleting
what the solver cannot model (PD1). *Judgment:* this is where Yo most clearly exceeds Whiley. A language
that must verify everything it has shrinks to what its prover models; the lenient mode is what lets Yo keep a
`HashMap` before the verifier has a map.

**Lesson.** RFC 3 is one more precedent for the open overflow question (WH6): Whiley, Why3's `mach.int`,
Dafny's `newtype` and Verus all state a machine integer as a mathematical integer in a range, and prove the
range.

## 4. Why3, by the five questions asked

### 4.1 Ghost code and its erasure rules

**Why3.** Ghost code "cannot affect the computation of the program results nor the content of the observable
memory", so it can be "erased without observable difference in the program outcome". *The Spirit of Ghost
Code* (2014; journal version 2016) reduces that to three bans, enforced by a type system with effects and
proved for a core calculus by bisimulation: regular code may not read ghost data, ghost code may not write
regular state, and ghost code must terminate. Fields, parameters, results and constructor arguments may be
ghost. A function marked `partial` "cannot be used in the ghost code".

| Rule | Why3 | Yo today |
| --- | --- | --- |
| Regular code does not read ghost data | typed | the escape gate (`Variable.is_ghost_binding`, `src/evaluator/builtins/contracts.yo:344`; `tests/spec/fixtures/negative/ghost-escape.yo`) |
| Ghost code does not write regular state | typed, by effect | stricter: a `ghost(...)` statement is a binding or a lemma call and nothing else (E0929, `src/diagnostics.yo:544`; `negative/ghost-statement-mutates-state.yo`) |
| Ghost code terminates | required | a recursive lemma with no `decreases` is a subset error and its user is `unproven` (**measured**, `p1`); a loop in a lemma needs `decreases` (`negative/lemma-body-loops.yo`) |
| A function that may not return is not ghost-callable | `partial` | a contracted function is not callable from a specification or a proof (E0928), for the same reason |
| Ghost-ness | inferred from the expression | written: every ghost statement says `ghost(...)` |
| Ghost mutable state | yes | no: a ghost binding cannot be assigned (**measured**, `p2`) |
| Ghost fields, parameters | yes | no (F2, planned) |
| Ghost results | yes | a lemma may return a labelled witness (`valid/lemma-witness.yo`) |

**Lesson.** Yo's rules are Why3's three bans, written without inference, which suits a model reading a diff.
The gaps are the two last rows but one. One more point is in Yo's favour: Whiley's RFC 11 found that a
`requires` naming a ghost parameter cannot be erased in a build that runs its checks, so debug and production
builds would differ in their signatures. Yo has no such split, because a clause that reads ghost state "cannot
run" and D14 item 2a makes it proved or a failure. F2 should say so when it is designed.

### 4.2 WhyML as a verification IR

**Why3.** WhyML's first job is to be a target: the JAR paper's own words are that "the main purpose of Why3 is
to be used as an intermediate language". What a front end gets is the VC generator, the drivers and the
sessions. What it pays is the mismatch. Whiley's account of the same move to Boogie is "we faced many
challenges in figuring out a good encoding and, unfortunately, encountered many dead ends along the way", and
a study it cites found Why3 verified "83% of the translated programs with the same outcome as Boogie". Creusot
moved in release 0.2 to Coma, a newer Why3 language whose "explicit abstraction barriers" split a routine into
an interface checked at each call and an implementation checked once, and gained inferred contracts for
simple Rust closures.

**Yo.** FV D4 and D5: no textual IR, terms in memory, SMT-LIB straight to the solver. *Judgment:* that stays
right. An IR pays when several front ends share one back end, and Yo has one front end; its bitvector integers
and origin-typed references are exactly what an integer-and-heap IR would encode badly. Two things are worth
taking without the IR. A dumped corpus of queries, which ADA_SPARK §2 phase 1 already owns (`--emit-smt` is
not in `yo verify --help` today). And Coma's barrier, which is Yo's own rule seen from outside: a function
with no contract "means its body" to a specification. Applied to a closure literal it is a design for N1
(WY8).

### 4.3 Multi-prover strategies and proof sessions

**Why3.** A session (`why3session.xml`) stores, per proof attempt, the prover, the limits, the result, the
time and the steps, and per goal a checksum and a shape, so that an edited file's goals are paired with the
old ones and marked obsolete (the fields are in the manual; the pairing by shape is *from memory*). `why3 replay` reruns everything and exits 1 on any difference; `--use-steps` replays
"by passing the step limits used by the former proof attempt"; `--obsolete-only` and `--merging-only` are the
cheap modes. Under `--smoke-detector`, "The negation of each proved goal is sent with the same timeout to the
prover that proved the original goal", and `deep` pushes the negation under the quantifiers and the implication
so that the premises join the context. The default strategies are a ladder: Z3, Alt-Ergo and CVC4 at 1 s each; the
same at 5 s; 1 s, then split the goal, then 10 s on each part; and at level 3, transformations
(`introduce_premises`, `inline_goal`, `split_all_full`) and 30 s.

**Yo.**

- *One solver.* Decided (FV D2, amended 2026-11-04; ADA_SPARK §2). The CI-only cvc5 oracle is allowed and not
  built. What has changed since is P7: the decision rested on "a solver limit must not fail a build", and at
  S7 it does (WY6).
- *Replay.* The cache is Why3's checksum half: the key is the sha256 of the query the solver receives, with
  position-independent names (`docs/en-US/FORMAL_VERIFICATION.md` §The solver). It lives in `yo-out/` and is
  not committed. There is no shape half and no record of what a proof cost last time, although
  `z3_rlimit_used_of` already reads the number (`src/verifier/z3.yo:885`, `driver.yo:475`). WY2.
- *Brittleness.* Planned as a count (`brittle`, `PROVED_BY_DEFAULT` §6 item 4), a seed sweep (F5) and unsat-core replay (F4,
  blocked: production code never calls `assume_named`, defined at `src/verifier/terms.yo:277`).
- *Smoke.* Built for the function's own premises and for `assumed()` callees: unsatisfiable `requires` or
  refinements give `contradictory` (**measured**, `p4`). Not built for a contracted callee nothing proved
  (**measured**, `p10`). WY3.
- *Split and retry.* Yo is per obligation already; F9 splits conjuncts. The level-3 transformations are the
  tactic surface TPD §5 excludes.

### 4.4 Lemma and induction support

**Why3.** Three forms. A `lemma` declaration is a goal that becomes a hypothesis of every later goal in scope
(*from memory*).
A `let lemma` function is a program whose contract, once proved, "is then added to the logical context and is
made available to provers", so it need not be called. Induction is a recursive lemma function with a
`variant`, an `[@induction]` attribute on a variable, or a transformation (`induction_ty_lex`). Scope is the
module system: a lemma is in context wherever its theory is imported with `use`, and nowhere else (*from
memory*).

**Yo.** A lemma is proved by induction through its own recursive call (`src/verifier/vc.yo:9830`) and is used
only where it is called. No lemma ships in `std/spec/` (two files, `numeric.yo` and `refine.yo`). T1, T2-lite
and T4b own the library, auto-induction and the trigger spelling; TPD §6 question 1 (explicit opt-in or
ambient by import) is open.

**Lesson.** Why3 answers that question by the import. *From memory:* its users answer the context growth
that causes by keeping lemmas in small theories. WY5.

### 4.5 Counter-example display

**Why3.** `--check-ce` will "Validate and categorize the counterexample using runtime-assertion checking". It
runs the program twice on the model's inputs. A normal run that fails the same annotation is a
*non-conformity*: "the code does not satisfy one of its annotations". If that run passes, a *giant-step* run
replaces each call and loop by one step that takes the written variables and the result from the model; a
failure there is a *sub-contract weakness*: "the annotations are not appropriate to achieve a proof". The
other outcomes are "Either of the above cases", a bad counter-example ("Sorry, we don't have a good
counterexample for you"), and a model that "could not be verified". On an Ada corpus of 247 checks the method named 57
non-conformities and 14 wrong counter-examples, left 22 ambiguous, and could not yet categorise 154. Values are
attached to source locations.

**Yo (measured, `p7`).**

```yo
pragma(Pragma.Verify);
{ assert } :: import("std/assert");

// A weak callee contract: is the counter-example told apart from a wrong body?
inc :: (fn(x : u32, requires(x < u32(100)), ensures(r > x)) -> (r : u32))(x + u32(1));

twice :: (fn(x : u32, requires(x < u32(50)), ensures(r == (x + u32(2)))) -> (r : u32))(inc(inc(x)));

// A wrong body with a right contract.
wrong :: (fn(x : u32, requires(x < u32(50)), ensures(r == (x + u32(2)))) -> (r : u32))(x + u32(3));
```

```text
  refuted  fn@p7.yo:6 [verify]
    fn@p7.yo:6/requires#0~2: REFUTED  counter-example: __ret_0 = #x00000064, x = #x00000000
    fn@p7.yo:6/ensures#0: REFUTED  counter-example: __ret_0 = #x00006002, __ret_1 = #x0000803b, x = #x00000000
  refuted  fn@p7.yo:9 [verify]
    fn@p7.yo:9/ensures#0: REFUTED  counter-example: x = #x00000000
```

`twice` is correct and `inc`'s contract is too weak; `wrong` is wrong. Both read `REFUTED`. The repair differs:
strengthen `inc`'s `ensures`, or fix `wrong`'s body. The only signal is the `__ret_N` names, which the manual
explains for loops (`__yo_hv`) and not for calls. And `i32` and `i8` values print unsigned: `x = #x80000000,
y = #xff` for two negative numbers (`p5`). WY1.

## 5. Where Yo already matches or exceeds them

Listed so nobody proposes it again.

| Whiley or Why3 | Yo today | Where |
| --- | --- | --- |
| Whiley: wall-clock limits of 10, 60 and 240 s decide a verdict | `:rlimit` per query, `:random-seed 0`; a wall-clock cut is `not cached` and never a verdict | `docs/en-US/FORMAL_VERIFICATION.md` §The solver |
| Whiley: its own prover, then a translation to Boogie | One pinned Z3, no IR, and "a self-hosted prover" a non-goal | `plans/ROADMAP.md` §Non-goals |
| Whiley: `unsafe` takes a function out of verification and trusts its specification | `assumed()` is probed for satisfiability, each use is probed for feasibility, every `ok` names what it rests on; P6 limits it to unsafe functions | FV manual §What a proof rests on |
| Whiley: no termination, so "non-terminating recursive functions can verify against almost any postcondition" | A recursive `logic` function or lemma owes `decreases`; a contracted function is not callable from a specification (E0928) | `p1`; FV manual §What erased code may call |
| Whiley: specifications are assumed well defined and the translator extracts the checks | A read or a divisor in a clause owes `index-in-bounds` or `divisor-nonzero` | DAFNY §3 |
| Whiley: a `property` is inlined and a `function` is uninterpreted; RFC 102 (2021) lets a property return a non-boolean | `logic` returns any type; an uncontracted function means its body; a contracted one its `ensures` | VERDICTS-92; FV manual |
| Whiley: `old` for the heap proposed in 2020 | `old(...)` on a `&mut` parameter since V5 | FV manual §The verifiable subset |
| Whiley: `i >= 0` must be written, or the type must be `nat` | `usize` | — |
| Whiley: `for` added in 2019 and 2021; the verifier's treatment left open | The list `for` verifies with no invariant owed; `produced(xs)` | `src/verifier/vc.yo:952` (`ForFrame`), `:6097` (`_for_term`) |
| Whiley: mandatory specifications for its library, by a hand sweep | D11a with a shrinking baseline and the `trivial` and `restated` probes | `DEFAULT_ON_VERIFICATION` §2.4 |
| Whiley: strings, sets, maps, resizable lists and `real` deleted to simplify the language | Every std type stays; what the solver cannot model is `runtime-checked` or gets a weak encoding (PD1) | `PROVED_BY_DEFAULT` §8 |
| Why3: the ghost bans | The same three, with no inference | §4.1 |
| Why3: the `for` rule, bounds implicit, the index one past the end at exit | VF-1's design, "as in Dafny and Verus" | `VERIFIED_FOR_LOOPS` §2 |
| Why3: a type with an invariant owes a witness | An unsatisfiable `requires` or refinement is `contradictory`, a failure in every mode | `p4`; `src/cli.yo:3148` |
| Why3: an `assert` is a cut | E1, landed (#1764) | TPD §4 item 1 |
| Why3: a session marks a proof obsolete when its goal's checksum changes | The cache key is the query's sha256, stable under line insertions and file renames | FV manual §The solver |
| Why3: C extraction rejects `int`, arrays, algebraic types and pattern matching | The verified language is the systems language | — |
| Why3: model fields on an abstract type | An observer: a contract-free `&Self` member a trait's clauses read | FV manual §Observers |

## 6. What was measured

`yo verify <file> --std-path <g1 std>` unless noted, a private `YO_VERIFY_CACHE_DIR`, Z3 5.1.0.

| Probe | Question | Outcome |
| --- | --- | --- |
| `p1` | Does a recursive lemma with no `decreases` prove `false`? | No. `subset — cannot verify: recursion (requires decreases(...) in the signature)`, and its user is `UNPROVEN  rests on the lemma …, which is not proved` |
| `p2`, `p2b`, `p2c` | Can a ghost binding be assigned? | No. `ghost(mut(steps) := u32(0))` verifies (`p2b`); `ghost(steps = (steps + u32(1)))` is E0917 "declared without `mut`", with the note "write `mut(steps)`" pointing at the line that has it (§10 finding 2) |
| `p3`, `p3b` | Is a refinement on a result, a local or a field read? | No. `-> Nat` returning `x` is `ok — no obligations`; a caller does not learn it (`refine#0` refuted with `__ret_0 = #xffffffff`); `(y : Nat) = x` owes nothing; a struct with refined fields is outside the subset |
| `p4` | Are unsatisfiable premises reported? | Yes: `contradictory … no input meets its requires`, for a `requires` and for a refinement |
| `p5` | How are signed values printed? | `x = #x80000000, y = #xff`; a parameter the goal does not mention is omitted |
| `p6` | A `while` with no invariant | `subset — cannot verify: while loop without a leading invariant(...)` (DA1 not landed) |
| `p7` | A weak callee contract against a wrong body | Both `REFUTED`; §4.5 |
| `p8` | A refined parameter passed from a caller the walk cannot enter | The caller is `n/a`, the callee `ok — 1 obligation(s) proved`; nothing proves or asserts the refinement |
| `p9` (`yo compile`, run) | A violated refinement at run time, against the same `requires` | `refine`: prints `10`, exit 0. `requires`: `requires failed: d != i32(0)`, exit 134 |
| `p10` | A caller whose proof rests on an unsatisfiable contract of an unwalked callee | `ok — 1 obligation(s) proved` for `ensures(r == i32(42))`; exit 0 from `verify` and `check` (§10 finding 1) |

## 7. Candidates

`WH` rows are Whiley's, `WY` rows Why3's. "Fit" is for code a model writes and a verifier checks.

| Id | What it is | Yo today | Fit | Cost and risk | Recommendation | Slot |
| --- | --- | --- | --- | --- | --- | --- |
| WH1 | A refinement runs where it can: a refined parameter's predicate is asserted at entry when its body can run, as a `requires` is | Not asserted (`p9`); an unwalked caller proves nothing (`p8`); the predicate must be a `logic` function. ADA_SPARK §4 item 1, unowned | High: `refine` is the shorter way to write a precondition and today the weaker one | M, codegen and the splice rule in `src/evaluator/builtins/contracts.yo`; a program that violated a refinement now aborts | **Adopt.** Rule on it with D17's widening | ruling v0.2.91; build 0.3.1 |
| WH2 | A refinement on a result or a local is proved where the value is produced, and until then the report says it was not read | `ok — no obligations` (`p3`); F1(a), F1(b) | High under D11a: a model that writes `-> Nat` believes it wrote a spec | S–M (F1's estimate); a census per slice, since a wrong program turns from `ok` to refuted | **Adopt** F1(b) then F1(a); the report line with S6a | report v0.2.91; build 0.3.x (stage B) |
| WH3 | A local's declared refinement is an implicit invariant of every loop that assigns it | None; needs WH2's F1(a) | High: the invariant an agent forgets is the one the type already states | S on top of F1(a); none beyond it | **Adopt** with F1(a) | 0.3.x (stage B) |
| WH4 | Bounded quantifiers can run: `forall(i : usize, (i < n) ==> P)` lowers to a loop of asserts | Proof-only (`src/evaluator/builtins/contracts.yo`); TPD R2 | Medium: RV-2 gains an oracle for the clauses that matter most | M; in an ordinary build it changes complexity (a `sorted` precondition makes binary search linear under `keep`) | **Investigate**, for `yo test --props` first | 0.3.x with RV-2; ordinary builds later |
| WH5 | Check before prove: generate from the refinement instead of filtering; a tiny exhaustive scope, then sampling; run the generator when a proof is `unproven` | RV-2 planned; generators "by type reflection", filtered by `requires` | High: a real counter-example needs no invariant and is never a false alarm | Riders on RV-2 (M–L as planned); none added | **Adopt** as riders | 0.3.x |
| WH6 | A machine integer is a mathematical integer in a proved range | Bitvectors; `issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md` open; no integer sort in `VcSort` (`src/verifier/terms.yo:55`) | — | — | **No new row**: two more precedents for the open question (DA3, AV11, E3) | 0.4 |
| WY1 | Counter-examples classified (wrong code, weak contract, unconfirmed) and printed as Yo literals | Raw bitvectors, one word `REFUTED` (`p5`, `p7`); ADA_SPARK §3 item 2, LE3 | Highest: it tells the agent which of two different repairs to make | Stage 1 S (literals; a class from the model's `__ret_N` and `__yo_hv` names); stage 2 M (run the function by CTFE); stage 3 L (giant-step). Never changes a verdict | **Adopt**, stage 1 first | 0.3.1; stage 2 0.3.x; stage 3 later |
| WY2 | A budget ledger: per obligation of std, the `rlimit` its proof used, committed beside RV-1's baseline; a replay reports each proof whose cost grew | The cache is not committed; `rlimit_used` is read and not reported; `brittle` is a planned count | Medium to high from stage A on: it is what makes a pin bump or an encoder change reviewable | S–M; needs stable obligation ids (K L1); a committed generated file churns | **Adopt**, after one measurement | 0.3.1 to 0.3.2 (stage A) |
| WY3 | Smoke every proof that rests on an unproved contract, not only on an `assumed()` one | Probes run for `assumed()` callees only; `p10` is `ok` | High: S6a makes "contracted, not proved" the normal state of a callee | S: the two probes exist (`_probe_assumed_contract` and `_run_call_probes`, `src/verifier/driver.yo:2109`, `:2167`); about one query per such call | **Adopt**; file as a bug | with S6a (v0.2.91) |
| WY4 | Ghost assignment: `ghost(g = e)` to a ghost binding declared `mut` | E0917 with wrong advice; `mut` in a ghost binding is accepted and inert (`p2`) | Medium: models reach for a ghost counter by reflex | S; the right-hand side is a specification expression, so the three bans hold | **Adopt**; before the freeze make the inert `mut` an error | E0929 v0.2.93; build 0.3.x |
| WY5 | A lemma's scope is the import of its module | Lemmas are called by name; T4b and TPD §6 question 1 open | Medium: a model already imports what it uses | Decides T1's layout; context growth is the risk Why3 users manage by hand | **Investigate** as the answer to TPD §6 question 1 | with T1 (0.3.x) |
| WY6 | A second prover on `unknown` only, as S7's valve before a hand-written check | One solver (FV D2); the cvc5 oracle allowed, not built | Unknown until measured | The oracle is 1–2 weeks (ADA_SPARK §2 phases 1 and 2); a fallback adds a pin and a trust story | **Investigate**: build the oracle in stage A, decide at stage C | measure 0.3.x; decide 0.4.x |
| WY7 | A type invariant owes a proof that the type is inhabited, at its declaration | `contradictory` per function that uses the premise (`p4`); AV10 and ADA_SPARK §4 item 3 not started | Low today | XS, as a rider | **Adopt** as a rider on AV10 | later |
| WY8 | A closure literal is transparent to the function it is passed to; a contract is owed only at a barrier | No closure in the subset; gap audit N1 has no design | High: it removes the contract from `opt.map(v => …)` | Design input only | **Investigate** as N1's first slice | 0.3.x doc; 0.4 build |

Sketches of syntax that does not exist are fenced `yo ignore`.

### WH1 A refinement runs where it can

**Whiley.** One predicate, four uses (§3.2). The predicate is ordinary executable code.

**Yo today.** `refine(T, p)` "evaluates to `T` — erased, zero runtime cost", and `p` must be a `logic`
function, which never runs. So (**measured**, `p9`):

```yo ignore
nz :: logic((fn(x : i32) -> bool)(x != i32(0)));
half_ref :: (fn(n : i32, d : refine(i32, nz)) -> i32)(n + d); // called with d == 0: returns
half_req :: (fn(n : i32, d : i32, requires(d != i32(0))) -> i32)(n + d); // called with d == 0: aborts
```

Erasure is not at risk: a refinement is an unenforced assumption, and rule 3 of SAFE_MODE_5B §5.1 keeps every
guard whose proof used one (`VcCtx.unenforced`, `src/verifier/vc.yo:1011`; G1a). What is at risk is the
meaning of the report. D17 says an obligation nothing checks at run time must be proved or the build fails,
and lists seven kinds. `refine#N` at a call is not among them, yet it is exactly that: no assert stands behind
it, and in `p8` the callee is `ok` on an assumption no caller established.

**Proposal.** Two rules, one principle.

- Where the predicate's body can run (no quantifier, no `==>`, no ghost collection, no recursive `logic`
  call), splice it as an entry assert, by the rule that already decides which `requires` clauses run. The
  predicate stays a `logic` function in the source; its body is inlined.
- Where it cannot run, `refine#N` joins D17's list: proved at every call, or the build fails.

**Cost and risk.** M. No syntax changes, so the freeze does not bind it, but the first rule changes behaviour
(a violating program aborts) and the second can fail a build. With 95.3% of std outside the subset, taking
only the second rule would make a refined parameter unusable; the first rule is what makes the second small.
std's `check_*` gates stay as the way to get an `Option`.

**Verdict: adopt.** Decide it in the PR that widens D17 (v0.2.91), since that PR's census is the place to
count the `refine#N` sites nothing checks. Build in 0.3.1 if it misses the freeze.

### WH2 and WH3 Refinements that flow, and the implicit loop invariant

**Whiley.** Checked at initialisation, reassignment and return; kept across a loop by an invariant the
translator adds.

**Yo today.** F1 records it and `p3` confirms it on this tree: a refined result is `ok — no obligations`, a
caller does not learn it, and a refined local is erased. Nothing reports that an annotation was ignored.

**Proposal.** F1(b), then F1(a), as F1 states them. Two additions from Whiley:

- **Until F1(b) lands, say so.** S6a's report names, per function, a refinement in a position the verifier
  does not read, in the same census that counts written invariants in unwalked loops
  (`issues/questions/2026-12-16-a-written-invariant-in-a-loop-nothing-walks-is-checked-by-nothing.md`). It is
  not a failure in 0.3. Adding the obligation later is subset growth and carries a census, as each VF slice
  does.
- **WH3.** When F1(a) lands, the refinement of a `mut` local is added to the invariant of every loop that
  assigns it, proved on entry and at each iteration like a written conjunct:

```yo ignore
(mut(lo) : Bounded(usize, 0, 4096)) = usize(0);
while(lo < limit, {
  invariant(lo <= limit); // `lo <= 4096` is not written: the type states it
  lo = step(lo);
});
```

**Verdict: adopt** F1(b) and F1(a) in `PROVED_BY_DEFAULT` stage B, WH3 with F1(a). F1's trigger (an M2 census)
can be dropped: D11a is the trigger, because a refined result is the shortest spec a model can write.

### WH4 and WH5 Specifications that run, for tests first

**Whiley.** Every quantifier is bounded, so every clause runs, and `check` exercises a function "without
writing any loop invariants" on a bounded scope. Its counter-examples "always correspond to real failures".
Its author records two limits: filtering generated values through a type invariant is "rather simplistic", and
sampling can yield "exactly zero" values that meet one. On 1,800 mutants sampling cost "only modest reductions
in bug-finding capability".

**Yo today.** RV-2 (`yo test --props`) is planned on the same idea: generate by type, keep what meets
`requires`, let the `ensures` assert. A quantified clause is proof-only, so RV-2 cannot use it as an oracle.

**Proposal.** WH5, three riders on RV-2: build a value of a refined type from its predicate where the
predicate is an interval or a std family (`Bounded`, `NonZero`, `Positive`) instead of filtering; run a small
exhaustive scope before sampling and report which was used; and run the generator on a function whose proof
ended `unproven`, because a concrete failure turns a give-up into a refutation. WH4: lower a range-guarded
`forall` to a loop inside `yo test --props` only. Under the default `proved_checks : Keep` an ordinary build
would otherwise run a linear check on every call of a function with a `sorted` precondition.

**Verdict: adopt WH5 as riders; investigate WH4**, and take it into ordinary builds only on a measurement of
what it does to D17's failure set and to run time.

### WY1 Counter-examples classified and rendered

**Why3.** §4.5.

**Yo today.** `p7` and `p5`. ADA_SPARK §3 item 2 proposes validation by CTFE with the classes `confirmed`,
`[SPEC]` and `unconfirmed`, sized M with a giant-step stage L, and notes it depends on rendering values as Yo
literals. None of it is started.

**Proposal.** Three stages, so that the first ships alone.

1. **Stage 1, S.** Print each value by its declared type (`x = i32(-2147483648)`, `b = true`), in the text
   and in the JSON `model`. When a model binds a `__ret_N` or a `__yo_hv` name, say what that means, with
   the call or the loop it stands for: `the result of inc(…) at 6:95 is only known through its ensures`.
   This is Why3's weak-contract class by syntax, and it costs no query.
2. **Stage 2, M.** Run the function by CTFE on the model's inputs. A failed clause is
   `non-conformity (confirmed by running it)`. A run that passes, with `__ret_N` values the real callee did
   not return, is `contract too weak`, and the first call whose real result differs from the model's is
   named. This goes one step past Why3, which names the category and not the call.
3. **Stage 3, L.** Giant-step for loops, where CTFE's result must be compared with the havoced state.

**Cost and risk.** No verdict changes and no source syntax; the JSON gains fields. CTFE cannot run a function
that takes an `Io` or reaches `unsafe(...)`: those stay `unconfirmed`, as 154 of the 247 checks in Why3's Ada
corpus stayed uncategorised.

**Verdict: adopt; stage 1 in v0.3.1.** *Judgment:* this is the largest gain for an agent loop in this study.
A model given `REFUTED` and a hex model for `twice` edits `twice`.

### WY2 A budget ledger and replay

**Why3.** §4.3: the session, `--use-steps`, and a replay that exits 1 on any difference.

**Yo today.** ADA_SPARK §6 judged sessions unnecessary: "With one deterministic solver, re-running is the
replay." That was written on 2026-11-04. On 2026-12-11 P7 made a give-up a build failure at S7 and stated the
price: "The verifier's completeness becomes part of what a `yo` upgrade may break". The defences named are a
count of proofs above a quarter of the budget and a cold re-proof at each release. A count says how many
proofs are brittle, not which ones moved. Whiley's record (§3.5) is what that looks like without a tool: one
Z3 point release fixed "most" hanging proofs in one program, and nobody could say what else it changed.

**Proposal.** RV-1's baseline gains, for `std/` only, one line per proved obligation: its stable id, the query
hash and `rlimit_used`. `yo verify --replay` proves as usual and reports, against the ledger, each obligation
whose cost grew by more than a factor (4, to start) and each that changed verdict. A solver pin bump or an
encoder change then arrives as a diff of that file in the PR that makes it, which is TPD R5 with an artifact.

**Cost and risk.** S–M. It needs K L1's stable ids: today an obligation's name carries a position. The file is
generated and will churn; one command writes it, and only `std/` commits it until the churn is measured.

**Verdict: adopt, after one measurement.** Prove `std/` and `tests/spec` under two encoder epochs or two Z3
builds and look at the distribution of `rlimit_used` ratios. If nothing moves by more than 2×, the count is
enough and this row closes.

### WY3 Smoke every proof that rests on an unproved contract

**Why3.** The smoke detector negates each proved goal, whatever it rests on.

**Yo today (measured, `p10`).**

```yo
pragma(Pragma.VerifyOrAssert);

// A contracted callee whose body the walk cannot enter (a range `for`), with an
// ensures no result can meet. Nothing proves it; it is asserted at run time.
oracle :: (fn(x : i32, n : usize, ensures(r > x, r < x)) -> (r : i32))({
  mut(acc) := x;
  for(usize(0) .. n, k => {
    acc = (acc + i32(1));
  });
  acc
});

// The caller's claim is false, and is proved from the callee's contract.
bad :: (fn(x : i32, ensures(r == i32(42))) -> (r : i32))(oracle(x, usize(3)));
```

```text
  subset   fn@p10.yo:4 [verify+] — cannot verify: for over something other than an ArrayList variable
  ok       fn@p10.yo:13 [verify+] — 1 obligation(s) proved
```

This is `issues/fixed/2026-11-13-a-contradictory-assumed-contract-makes-every-caller-proved.md` with
`assumed()` replaced by a body the walk cannot enter. The fix for that issue (S2 of
`DEFAULT_ON_VERIFICATION`) probes `assumed()` contracts and the calls to them. A contracted function that is
`runtime-checked` is the same kind of premise, and so is every function of a dependency (D10: its contracts
"are the consumer's assumptions"). At run time `oracle`'s kept assert stops the program, so no wrong value
escapes; the defect is that the report says `bad` was proved. `PROVED_BY_DEFAULT` §2 item 3 already asks for
both probes on unsafe functions.

**Proposal.** Run the contract probe on every contracted function this run does not prove, and the call probe
after every call to one. `ok` lines gain `rests on runtime-checked: …` beside `rests on assumed: …`.

**Cost and risk.** S; about one small-budget query per such call, 42 ms cold by S2's measurement, and D16 says
the cost does not gate. The contract probe cannot encode a contract outside the subset (std's nine `ArrayList`
contracts are "not probed" today); the call probe still covers each use.

**Verdict: adopt, with S6a.** After S6a most callees of most functions are contracted and unproved, so this is
the common case of the default mode.

### WY4 Ghost assignment

**Why3.** A ghost reference is assigned by ghost code; the type system keeps it out of regular code.

**Yo today.** `ghost(name := e)` binds once. `ghost(mut(steps) := u32(0))` is accepted and the `mut` is
dropped; `ghost(steps = (steps + u32(1)))` is then E0917 (`p2`). A proof that needs a count of iterations, a
running witness or the set of keys seen so far has `produced(xs)` in a list `for` and nothing in a `while`.

**Proposal.** `ghost(g = e)` where `g` is a ghost binding declared `mut` and `e` is a specification
expression. The verifier treats it as it treats any assignment (`g` joins the loop's havoc set); codegen emits
nothing. The three bans hold by construction: `g` is ghost, so regular code cannot read it; the target is
ghost, so no regular state is written; `e` is a specification expression, which the rules of §4.1 already
keep terminating.

**Cost and risk.** S. It adds one form to E0929's list, after the freeze, which is additive. Before the
freeze one thing should change: `ghost(mut(g) := e)` must be an error (E0929) for as long as the `mut` means
nothing, so that 0.3 does not accept a spelling whose meaning changes later.

**Verdict: adopt; the E0929 rule in v0.2.93, the form in 0.3.x.**

### WY5 A lemma's scope is the import

**Why3.** §4.4.

**Yo today.** TPD §4 item 3 recommends "explicit opt-in per function or module, plus one curated default
group", and leaves the choice open as §6 question 1.

**Proposal.** Why3's answer fits Yo's module system with no new word: a lemma that declares a trigger (T4b)
is in a function's context when the function's module imports the lemma's module by name.
`{ count_push_frame } :: import("std/spec/list-lemmas");` is the opt-in, per module, visible in a diff, and
already what a model writes. T1's files are then cut small, one family each, because the import is the unit
of context.

**Verdict: investigate, as the answer to TPD §6 question 1, when T1 starts.** What would decide it: T4a's
instantiation counts on T1's first family with the whole file imported against one lemma imported.

### WY6 A second prover as S7's valve

**Why3.** The whole design: the level-0 strategy already runs three provers.

**Yo today.** One solver, by a decision the maintainer confirmed on 2026-11-04 with a reopening trigger: cvc5
proving at least 10% of Z3's `unproven`, or catching a disagreement. The oracle that would measure it is not
built, and "today the post-escalation `unproven` set is empty".

**What changed.** P7. At S7 an `unproven` fails the build and the author's valve is a run-time check written
by hand; PD6 treats more than 30% of obligations closed that way as a failure of the plan. A fallback prover
that runs only on `unknown`, pinned, under its own deterministic budget, would be a valve that writes no
code. It would also put a second solver's bugs under every erased check it proved.

**Verdict: investigate; do not reopen D2.** Build ADA_SPARK's phases 1 and 2 during stage A so that the
`cvc5-only-proved` number exists on std's real `unproven` set, which stage B will produce. Decide at stage C.

### WY7 and WY8 Two design riders

**WY7.** Why3 generates a VC that a type with an invariant has a value, "to prevent the introduction of a
logical inconsistency", and a `by` clause supplies the witness. When AV10's `type_invariant` is designed, the
declaration owes the same proof once, instead of each function that takes the type reporting `contradictory`.

**WY8.** Coma checks a routine's interface at each call and its implementation once, and what stands before
the barrier is visible to the caller; Creusot got closure contracts inferred from it. Yo's rule for a function
with no contract is the same rule. For N1 it gives a first slice with no new syntax: a closure literal passed
directly to a function whose body the verifier walks is inlined at its call, and only a closure that crosses a
contracted boundary needs the `pre(f, x)` and `post(f, x, r)` terms N1 sketches.

## 8. Rejected, with the reason

| Item | Source | Why |
| --- | --- | --- |
| Flow typing, union and negation types, `x is T` | Whiley | Enums and `match` cover it; smart casts and union types are standing rejections (gap audit §6) |
| Structural typing | Whiley | Yo is nominal; type identity is the soundness campaign's hardest area (`DEPENDENT_TYPES_POSITION` reason 1) |
| Unbounded `int` as the run-time integer | Whiley | Whiley's own RFC 3 retreats from it for efficiency and foreign code; WH6 is the specification-side half |
| A purpose-built prover | Whiley | 83.6% against 96.6%; ROADMAP non-goal |
| Deleting features to keep the language simple to verify | Whiley | PD1 takes the opposite route for what the solver cannot model: a weak encoding, never a refusal |
| `unsafe` as a valve for a proof the solver cannot find | Whiley | P6: no trusted contract off an unsafe function; the valve is a check that runs |
| Wall-clock limits as verdicts | Whiley, Why3 | FV D7 |
| A different signature for checked and production builds | Whiley RFC 11 | A clause that reads ghost state cannot run (D14 item 2a), so nothing needs the ghost value at run time |
| The tick operator `'*e`; two-state `variant` properties | Whiley RFC 67, RFC 102 | `old(...)`; frames are `issues/retired/modifies-clause-for-callee-side-effects.md` |
| WhyML, Coma or Boogie as an IR or a back end | Why3, Whiley | FV D4, D5; one front end; Whiley's "dead ends" (§4.2) |
| Strategies as a language; transformations (`inline_goal`, `induction_ty_lex`, `compute`) | Why3 | TPD §5's tactic test. Split-and-retry is F9; induction is T2-lite |
| A prover portfolio by default | Why3 | FV D2; ADA_SPARK §2. WY6 keeps only the measurement |
| `A by B` and `A so B` inside a formula | Why3 | E2's `assert_by` is the statement form; a hint inside an `ensures` is one more thing to erase |
| `check { }` (prove without assuming), `assume { }` | Why3 | TPD §6 question 2; F15 |
| `at` labels | Why3 | A ghost binding at the point (`valid/ghost-binding.yo`) |
| `diverges` as an effect | Why3 | AN3 owns termination reporting |
| Inferred ghost-ness | Why3 | The written `ghost(...)` is what a model reviewing a diff reads |
| Sessions with transformation trees, the IDE, Coq as a prover | Why3 | No proof state (TPD §5); WY2 keeps the one number worth recording |
| Extraction drivers | Why3 | Yo compiles itself to C11 |

## 9. Ranked top five

1. **WY3, smoke every proof that rests on an unproved contract.** S6a ships in v0.2.91 and makes an unproved
   contracted callee the normal case. An `ok` that is false through such a callee is the defect S2 fixed for
   `assumed()`. Small, and it should land with S6a.
2. **WY1, classified counter-examples.** The refutation is the product of the default mode ("a model gains
   more from a counter-example at compile time than a human does"), and today two different repairs get the
   same word and a hex dump. Stage 1 is small and changes no verdict. v0.3.1.
3. **WH1, a refinement runs where it can.** It closes the one place a specification is silently weaker than
   the `requires` that says the same thing, and it is D17's principle applied to a kind D17 does not list.
   Ruling in v0.2.91.
4. **WY2, the budget ledger.** S7 makes solver completeness a compatibility surface. Whiley shows what
   managing that by anecdote looks like, and Why3 what the instrument is. Stage A.
5. **WH2 with WH3, refinements that flow and the implicit loop invariant.** Under D11a the refined result is
   the shortest specification a model can write, and it is unread today. Stage B.

Next: WY4 (small, and its E0929 half is before the freeze), WH5 (riders that cost nothing extra), WY5.

## 10. Findings to file

This study was read-only, so neither is filed. Both reproducers are in `/tmp/fable-whiley/`.

1. **A caller is `ok` when its proof rests on an unsatisfiable contract of a callee the walk cannot enter**
   (`p10`; §7 WY3). Proposed severity S2, as for the `assumed()` case it repeats. `yo verify` and `yo check`
   exit 0 in a `verify+` module. The run-time assert of the callee still stands, so the binary does not return
   a wrong value. Measured on the `integ-v0290-g1` binary; in the release candidate the call probe is still
   scoped to `assumed()` callees (`_is_assumed_callee`, `src/verifier/driver.yo:2039`; the probe's doc comment
   at `:2159`).
2. **`ghost(mut(g) := e)` is accepted and `g` is immutable; the E0917 on a later `ghost(g = …)` says "write
   `mut(g)`" and points at the binding that has it** (`p2`, `p2c`). Proposed severity S3 (a diagnostic that
   sends the reader to a fix already made). The statement should be E0929, which is the rule that applies.

Measured and already recorded elsewhere, so not filed: a refined result or local is read by nothing (F1, "Yo
today"), and a violated refinement is not checked at run time (ADA_SPARK §4 item 1). The question that item
asked to be filed is not in `issues/questions/`; WH1 is its recommendation.

## 11. Open questions, with recommendations

1. **Does `refine#N` belong in D17's list?** *Recommendation:* yes, for a predicate that cannot run, and an
   entry assert for one that can (WH1). Taking the first half alone would fail most builds that use a refined
   parameter.
2. **Should a refinement the verifier does not read be an error in 0.3?** *Recommendation:* no. std's gates
   return `Option(NonZero(T))` and the tests have refined results; report it per function in S6a's census and
   give it an obligation in stage B (WH2).
3. **Is a committed ledger worth its churn?** *Recommendation:* decide on the measurement WY2 names. Do not
   commit a file before it.
4. **Does P7 reopen the single-solver decision?** *Recommendation:* not yet. It changes what the oracle's
   number is for, so build the oracle earlier than ADA_SPARK's schedule assumed (WY6).
5. **Should a bounded quantifier run in an ordinary build?** *Recommendation:* in `yo test --props` only,
   until a measurement shows what it removes from D17's failure set and what it adds to run time (WH4).
6. **Where does the overflow question go?** Unchanged by this study: Whiley's RFC 3 and Why3's `mach.int` are
   two more tools that prove a range over mathematical integers. *Recommendation:* decide it with v0.4.0's
   erase-by-default theme, since overflow guards are the checks `erase` most wants to remove.

## 12. Sources

Read 2026-12-16 unless marked. Quotation marks are the source's words.

**Whiley.**

- STD.wy's build file, `https://raw.githubusercontent.com/Whiley/STD.wy/master/wy.toml`: quoted in §3.1.
- D. J. Pearce, M. Utting, L. Groves, *Verifying Whiley Programs with Boogie*, Journal of Automated Reasoning
  (2022), `https://link.springer.com/article/10.1007/s10817-022-09619-1`: the evaluation (731 valid and 461
  invalid tests; 604 passed by both verifiers, 7 more by the native one, 102 more by Boogie; timings; the
  `-useArrayTheory` counts), the encoding of type invariants, the brittleness notes, the related-work
  quotations, the conclusion. Read as the publisher's HTML in three parts; the summary of the middle part
  did not cover counter-examples or `unsafe`.
- D. J. Pearce, *Verifying the Whiley Standard Library* (2021-10-27),
  `https://whileydave.com/2021/10/27/verifying-the-whiley-standard-library/`: the mandatory rule, "laborious",
  `unsafe` on `copy`.
- D. J. Pearce, *Automated Testing for Whiley* (2020-12-02),
  `https://whileydave.com/2020/12/02/automated-testing-for-whiley/`: `check`, generation, its limits.
- J. Chin, D. J. Pearce, *Finding Bugs with Specification-Based Testing is Easy!*, Programming 5(3), 2021,
  `https://arxiv.org/abs/2103.00032`: abstract only (1,800 mutants; sampling).
- Whiley RFCs, `https://github.com/Whiley/RFCs/tree/master/text`: 0003 (statically sized types), 0011 (ghost
  modifier), 0015 (purity), 0063 (`for`), 0067 (old values), 0085 (array iteration), 0102 (property syntax).
  Each is a proposal with a start date; none states whether it was accepted, and this study does not claim
  that any was implemented as written.
- A search summary of the 2018 tutorial (*An Introduction to Software Verification with Whiley*) for the
  10-second limit of the online tool; the tutorial itself was not read.
- `https://whiley.org/learn/` (the three commands; the guides), `https://github.com/Whiley/WhileyCompiler`
  (WyIL; JavaScript generation in a separate back end), `https://github.com/utting/whiley2boogie` (the
  two-command counter-example workflow), and the encyclopedia entry
  `https://en.wikipedia.org/wiki/Whiley_(programming_language)` (history, the removed features, release 0.6.1,
  lifetimes without ownership).
- **Not read:** D. J. Pearce, L. Groves, *Designing a Verifying Compiler: Lessons Learned from Developing
  Whiley*, Science of Computer Programming 113 (2015). The publisher refused the fetch and no PDF text
  extractor was at hand; §3.3's "frustrating" comes from a search excerpt of that paper and should be checked
  before it is quoted further. Also not read: the Whiley language specification, the 2018 tutorial, the GPCE
  2022 keynote and the 2015 range-analysis paper beyond its abstract. The spelling of a constrained type
  declaration in §3.2 is from memory.

**Why3.**

- The Why3 manual as served at `https://why3.org/doc/` (a search result titles it 1.9.0): *The Why3 Tools*
  (`manpages.html`: `why3 replay` and its options, the smoke detector, the strategies, `why3 session`,
  `--check-ce` and its five outcomes), *Language Reference* (`syntaxref.html`: ghost code, lemma functions,
  `by` and `so`, type invariants and the witness, the `for` rule, `old` and `at`, `partial`, `diverges`),
  *Why3 by Examples* (`whyml.html`: termination, type invariants), *Executing WhyML Programs* (`exec.html`:
  extraction and the C driver's restrictions), *Technical Informations* (`technical.html`: the strategy
  language, the default strategies, the transformations, the session file's fields, the attributes).
- J.-C. Filliâtre, L. Gondelman, A. Paskevich, *The Spirit of Ghost Code*, CAV 2014 and Formal Methods in
  System Design 48(3), 2016, `https://hal.science/hal-01396864`: abstract, and Gondelman's slides for the
  three principles.
- B. Becker, C. Belo Lourenço, C. Marché, *Explaining Counterexamples with Giant-Step Assertion Checking*,
  F-IDE 2021, `https://arxiv.org/abs/2108.02967`: the two categories, the procedure, the numbers.
- A. Paskevich, P. Patault, J.-C. Filliâtre, *Coma, an Intermediate Verification Language with Explicit
  Abstraction Barriers*, ESOP 2025: search summary only (the barrier; Creusot 0.2; closure contracts).
- `mach.int` as Why3's machine-integer library with range preconditions is from memory beyond what
  `exec.html` says of it.

**Yo.** `~/Workspace/Yo-wt/integ-v0290-final` at `92858b5c8`; the binary `yo 0.2.89` of
`~/Workspace/Yo-wt/integ-v0290-g1` with that tree's `std`; Z3 5.1.0. Probes `p1` to `p10` in
`/tmp/fable-whiley/`, outside every repository.
