# A proof kernel written in Yo

**Status: DECIDED 2026-12-19 (maintainer) — backlog. Published: K0 and K1 (v0.2.92), K2 (v0.2.93), KS, KY and KR
(v0.2.95), KE's setting `--proved-checks erase` (v0.2.100, §11.2). Next: K4 and K5, then K6. Of K3 the kernel has accepted Lean's core
and all of Mathlib, once ([`KERNEL_LEAN_CORE_TRIAL`](KERNEL_LEAN_CORE_TRIAL.md)); the nightly run is not built.**

> **Audited 2026-12-29 (issue #2910).** What it changed is folded into the text: what an erased check may take with it
> (§11.5), the two questions a prover without a solver can answer about a wrong contract and an author's way out
> (§11.2), the accounting of the cache (§11.7), and what is measured before which pass (§11.8).

> **Amended 2026-12-24 (design adviser; [`VERDICTS-136`](../verdicts/VERDICTS-136-prove-and-erase-in-stages.md); §11):** the builds prove what they can before parity, from obligations generated over YIR, and erase a proved check on request. §11 has the decisions K-D8 to K-D13, the steps KY, KR, KE and KE2, the rule of erasure, the nets, the pass order and the lanes. It amends K-D2 (Z3 stays in CI until K6), K-D7 (the kernel path does not wait for K6), §3's "the walk stays", §5's K4, K5 and last rows, and §6's order. The maintainer may overturn it.

The maintainer decided, after the audit of Rattle
([`RATTLE_ADOPTION_CANDIDATES.md`](RATTLE_ADOPTION_CANDIDATES.md) §13): "implementing a theorem prover or using
existing theorem prover is a must. And we must get rid of Z3", then "a Lean-compatible checker written in Yo is
the correct direction to go", and, of removing Z3 from the product now with the checks kept at run time, "Let's
do that". That audit had recommended against a prover of Yo's own. Its counts are this plan's cost estimate, and
§7 keeps its objections as the risks.

Touches: DEFAULT_ON_VERIFICATION.D2, DEFAULT_ON_VERIFICATION.D7, DEFAULT_ON_VERIFICATION.D9, DEFAULT_ON_VERIFICATION.D14, DEFAULT_ON_VERIFICATION.D15, DEFAULT_ON_VERIFICATION.D17

Fact base: `origin/develop` `2d76461848`; Rattle at `3237c1496`; the Lean Kernel Arena
(<https://arena.lean-lang.org/>) and `ammkrn/nanoda_lib` as read on 2026-12-19. **M** marks a figure counted for
this document, *Estimate* a figure nobody has measured, *Judgment* an assessment.

## 1. The decisions

| # | Decision (maintainer, 2026-12-19) |
| --- | --- |
| K-D1 | **Proofs are checked by a kernel for Lean 4's type theory, written in Yo.** It reads the declarations Lean exports and checks each one. It is the only trusted prover code |
| K-D2 | **Z3 leaves the product now (K0).** No build fetches or calls a solver, and no command, flag or variable of `yo` names one. Every clause that can run is asserted at run time, in every build. Z3 stays in CI as tests only: the internal verifier tests call it in-process, in one job, over `tests/spec`, `std/spec` and `std/collections`. It leaves CI when K4's encoder replaces `encode.yo`: its last verdicts are recorded and its code is deleted. *Amended 2026-12-21 (maintainer, option B). It read "Z3 stays in CI as the oracle over `tests/spec` until K6, and is then deleted"*. *Amended 2026-12-24 (K-D12, §11): Z3 stays in CI until K6 after all, because it is the judge of the YIR generator's obligations (§11.6, N2 and N3); `encode.yo` is kept beside the Lean encoder* |
| K-D3 | **A proof about a Yo program is written in Yo.** `requires`, `ensures`, `invariant`, `decreases`, `logic`, `lemma`, `law` and `ghost(...)` stay. The Lean proposition an obligation becomes and the Lean term that proves it are compiler output, as SMT-LIB is today |
| K-D4 | **Mathlib is checked, not translated.** Yo's kernel checks Lean's own export of Mathlib, so a statement means what it means in Lean. New mathematics is written in Lean and elaborated by Lean, which is not trusted for it, because the kernel checks every term |
| K-D5 | **No tactic language and no dependent types in Yo.** Dependent types are in the kernel's term language, not in Yo's type system ([`DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md) stands). The search that finds a proof is a closed set of passes, and §9's test for a tactic stands |
| K-D6 | **A clause means what it does when it runs.** Machine integers keep their exact, wrapping meaning (FORMAL_VERIFICATION D6 stands). The kernel path models them as Lean's bit-vectors, and as integers modulo 2^w where arithmetic decides the goal |
| K-D7 | **`yo verify` is deleted at K0; one prover, in the commands that build, from K6; `yo kernel` checks Lean exports only** (maintainer, 2026-12-21: "If we decide to delete the `yo verify` subcommand in the future, then I suggest we delete it right away, otherwise it could be misleading"). With it go `build.verify`, `--proved-checks` and `proved_checks`, `yo init`'s `spec/` scaffold and every solver flag. Proving a Yo program is the job of `yo check`, `yo compile` and `yo build` (DEFAULT_ON_VERIFICATION D10); from K0 to K6 they prove nothing and say so. The kernel path is built behind an internal harness and `yo check --lean-export` from K4, and enters the three commands once, at K6, under S6a's rule; the per-function report arrives on `yo check` then, and erasure at S6b. `yo kernel check <export>` reads a Lean export and never Yo source. *Amended 2026-12-24 (K-D8, §11): the kernel path enters the three commands at KR, before parity, as a report of what was proved; erasure on request is KE; what waits for K6 is S6a's rule and S7. The report's flags and `--proved-checks` keep the names given here* |

K-D6 corrects two answers given to the maintainer on 2026-12-19, which said that mathematical integers in a
clause were required before the freeze. They are not. From K0 the run-time assert is what a clause means, and a
proof has to be about that same meaning. This plan needs no change to the language.

## 2. What it reverses

| Standing decision | Where | Now |
| --- | --- | --- |
| "A self-hosted prover stays a non-goal" | [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) §5 (archived with this decision; §9 has what carries over); `plans/ROADMAP.md`, Non-goals | reversed by K-D1 |
| "Z3 only" | [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md) D2 | Z3 is out of the product at K0, is CI's oracle as tests only until K6 (K-D12), and is then gone |
| "The solver must run wherever `yo` runs" | DEFAULT_ON_VERIFICATION D9 | superseded by K-D2: no solver runs where `yo` runs |
| "keep Z3" (2026-11-04) | [`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md), addendum | reversed |
| Tier 4, "a proof engine inside Yo", is "never" | [`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) (archived with this decision) | reversed |
| "`yo verify` with the pinned Z3 stays the only proof path a Yo author uses" | [`PROVEN_CORE.md`](PROVEN_CORE.md) V4 | the path becomes the kernel's; PROVEN_CORE's "contracts read as Lean propositions over Core" is K4's target |
| Erase by default at v0.4.0; proved by default at about v0.6.0 | DEFAULT_ON_VERIFICATION S6b, D15; [`PROVED_BY_DEFAULT.md`](PROVED_BY_DEFAULT.md) S7 | S6b has its own gates and does not wait for K6 (§11.2); S7 waits for K6; D15's rule stands, with the kernel path in the solver's place |
| The default mode's overhead is profiled and optimized | DEFAULT_ON_VERIFICATION §4 G3, D16 | dropped: no build runs a solver |

What stands: D11a (written specs for every function, [`VERDICTS-104`](../verdicts/VERDICTS-104.md)), now as
contracts checked at run time; D17's "a solver-less run passes with G6's one line"; partial correctness
(FORMAL_VERIFICATION D12); the `unsafe(...)` boundary of PROVED_BY_DEFAULT; and the audit's answers on
compile-time evaluation ([`RATTLE_ADOPTION_CANDIDATES.md`](RATTLE_ADOPTION_CANDIDATES.md) §13 Q2, Q3): the kernel
is compiled code in `src/`, not a compile-time library.

## 3. The design

```text
Yo source ──► evaluator ──► the walk (vc.yo) ──► obligations
                                                     │  K4: each is a Lean proposition
                                                     ▼
                                    search passes (untrusted, in Yo)  ──► a Lean term, or an open goal
                                                     │
                                                     ▼
Lean's export of Mathlib ──────────────────►  the kernel (trusted, in Yo)  ──► yes or no
```

**The kernel.** A type checker for Lean 4's theory: universe levels, dependent function types, inductive types
with their recursors, quotients, projections, proof irrelevance, and the accelerated natural-number and string
literals. It reads the format of Lean's own exporter (`leanprover/lean4export`), which is JSON. The work is
bounded and has a public measure. The Lean Kernel Arena lists 50 checkers, 33 of which check Mathlib, in
languages from Rust to COBOL. Its suite, as its page listed it on 2026-12-20 (<https://arena.lean-lang.org/>), has
196 invalid proofs that must be rejected, 248 valid ones and 11 corner cases, in an 11.9 MB download (the
2026-12-19 reading had 98, 150, 30 and 8.4 MB). The fastest check Mathlib in about 50 s of virtual CPU time and 1.6 GB, and Lean's own kernel takes
33.5 min.

**What a Yo author writes.** What they write today. A loop still owes its invariant:

```yo
sum_to :: (
  fn(
    n : i32,
    requires(n >= i32(0), n <= i32(1000)),
    ensures(r == ((n * (n + i32(1))) / i32(2)))
  ) -> (r : i32)
)({
  mut(i) := i32(0);
  mut(acc) := i32(0);
  while(
    i < n,
    invariant(i >= i32(0), i <= n, acc == ((i * (i + i32(1))) / i32(2))),
    decreases(n - i),
    {
      i = (i + i32(1));
      acc = (acc + i);
    }
  );
  acc
});
```

**Obligations (K4).** *Amended 2026-12-24 (K-D9, §11.3): the obligations of a body come from a generator over
YIR, one per `check` statement, and the diagram's "the walk (vc.yo)" is that generator; the tree walk's
translation of a clause that cannot run is what stays of it.* The walk stays: the havoc rule for a loop, the call
rule, `old`, the frame of a call. What it emits changes, from SMT-LIB to a Lean proposition over Lean core's own `BitVec`, `Int`, `List` and `Array`. A
`logic` function becomes a Lean definition by well-founded recursion on its `decreases`. A `lemma` becomes a
theorem, and its recursive call is the induction hypothesis. `assumed()` becomes an axiom, listed on every result
that rests on it.

**Search (K5).** Passes written in Yo, each of which returns a Lean term or stops at a named limit with the open
goal and its facts: rewriting with a lemma set, congruence closure, instantiation of a quantified fact at the
terms in sight, linear integer arithmetic, and bit-vectors by a SAT solver whose answer comes with a certificate.
They are not trusted, because the kernel checks what they return. An author closes what they leave with the
proof steps Yo has or plans: a `lemma` call, `assert_by`, `calc`.

**Lean's own definitions, and who needs Lean installed.** A proposition about `BitVec` or `List` names Lean
core's declarations, so the kernel needs them in its environment. `yo` ships them: a slice of Lean core's export,
in std. *Amended 2026-12-25 (K-D15, §11.7): there is no cached environment.* Each process checks the slice's
definitions again, and its theorems are statements whose proofs CI's kernel checked. So
proving a Yo program needs no Lean on the author's machine: the walk, the search and the kernel are all in `yo`.
Lean is needed in three places, none of them a user's build: whoever changes the slice, which is then in the tree; K3's
job, which exports Mathlib (§10); and an author who writes new mathematics in Lean to cite it (§8, question 3).

**Until then.** A clause that can run is asserted at run time. A clause that cannot run (a `forall`, an
`exists`, a `logic` call) is counted `unchecked` in the build's summary, which names the first five by function and
line. The full list is the manual's: a clause
that quantifies, uses `==>` or a std/spec ghost collection (`seq_*`, `seq_of`, `ms_*`, `set_*`, `str_bytes`),
uses `distinct` or calls a `logic` function, and every `lemma`, `law` and `decreases`. (*Amended 2026-12-25: a
loop's `invariant` left this list. One that can run is checked at the head of its loop, on entry and after every
turn; `PROOF_KERNEL.invariant-runs`.*) Until K6,
CI's tests check the ones in `tests/spec`, `std/spec` and `std/collections` with Z3. Anywhere else such a clause is
type-checked and nothing else. So a function is specified only by a
clause that runs, and the sweep of std adds no clause of this kind outside those three places.

## 4. Questions the maintainer asked

**How many lines of Yo is the kernel?** *Estimate:* 10,000 to 14,000, with 2,000 to 3,000 of tests. The anchor
is `nanoda_lib`, a checker in the arena: 10,305 lines of Rust in `src/` (M: `wc -l`), of which about 1,300 are
tests and 1,200 are printers, and it takes its big integers from a crate. Yo's std had none (A: grepped `std/`
for `bigint` and `bignum`), so K1 wrote them first: `std/big-nat`.

| Part | Lines of Yo (*Estimate*) |
| --- | --- |
| Big naturals in std: add, subtract, multiply, divide, remainder, power, gcd, bit operations, decimal text | 1,500 to 2,000 (built, K1: `std/big-nat.yo` is 991 lines, 150 of them comments, M: `wc -l`) |
| The export reader | 1,000 |
| Names and universe levels | 700 |
| Terms: a shared arena, instantiate, abstract, caches | 1,500 |
| Environment and declarations | 500 |
| Weak head normal form, type inference, definitional equality | 3,000 |
| Inductive types and their recursors | 2,500 |
| Quotients, literals and the accelerated primitives | 800 |
| The driver, its diagnostics and a printer of statements | 1,200 |

That is the kernel alone. K4's encoder replaces `src/verifier/encode.yo` (846 lines) with, by *estimate*, 2,000
to 4,000. K5's search is the large part: AnTT's tactics are 82,756 lines of Rust, and a first useful set in Yo
is, by *estimate*, 20,000 to 40,000 lines.

**Are proofs written in Lean or in Yo?** In Yo, for a Yo program (K-D3). Nobody writes the Lean term, as nobody
writes SMT-LIB today. Lean source is for mathematics: Mathlib and whatever is added to it (K-D4). One bridge is
left open (§8): citing an imported Lean theorem as a Yo `lemma`, so that a fact too hard for the search can be
proved once in Lean.

**Is it faster than Z3?** Not known, and not compared. The kernel's part is small: the fastest checkers in the
arena go through all of Mathlib in about 50 s of CPU time. The search's cost is what KS and K5 measure. The
figure this paragraph gave for Z3 (171 to 176 s for 225 functions) measured the harness, which starts one solver
process per query; it is withdrawn (issue #2597, finding 8). For an obligation Z3 closes by search and a pass
cannot, the cost moves to the author.

**Is there more proof code to write?** Yes, some. The search will close fewer goals unaided than Z3 does, and
each one it leaves is a `ghost(...)` lemma call or an `assert_by`. How much is what K5 measures: K6's gate counts
the proof steps added to the fixtures to reach parity. The bounds are known. Below: nothing, where a pass decides
the goal. Above: Rattle's 3 to 16 lines per line of code, which is what a weak search costs.

**Does proving need Lean installed?** No (§3). Checking Mathlib does (§10).

**Can Lean check a Yo proof?** Yes, from K4, as a second opinion that no build needs. An obligation is a
proposition over Lean core's own declarations and its proof is a term of Lean 4's theory, so `yo` can write both
in the export format the kernel reads, and any checker of that format can check them again: the arena runs
Lean's official kernel on such files, beside `nanoda_lib` and `lean4lean`. A pass there says that the term proves
the proposition, so a hole in Yo's kernel shows as a disagreement. It does not say that the proposition is the
right obligation for the Yo program: the walk and K4's encoder stay trusted. A goal closed by a trusted checker
written in Yo (§8, question 2) has no term, and Lean sees it as an axiom.

**Does the verification design change? Is `invariant` removed?** No, and since v0.2.95 one that can run is also
checked when the program runs. An invariant is owed by the rule for loops, not by Z3: Rattle, whose proofs a kernel checks, makes its authors write one for every loop
([`RATTLE_ADOPTION_CANDIDATES.md`](RATTLE_ADOPTION_CANDIDATES.md) §3).

| | Stays | Changes |
| --- | --- | --- |
| Clauses | `requires`, `ensures`, `invariant`, `decreases`, `old`, `forall`, `exists` | nothing |
| Specification code | `logic`, `lemma`, `law`, `ghost(...)`, `assumed()` | nothing in the surface; `assumed()` is listed as an axiom |
| Integers | exact width, wrapping (K-D6) | the encoding, not the meaning |
| Termination | required of `logic` and `lemma`; a function is proved partially correct | nothing |
| Solver knobs | | `--rlimit`, the 20× retry, `:pattern` triggers and the `unknown` reasons go with Z3; a pass has a step limit, and names it |
| A failed proof | the obligation's id and place | a counter-example only where a pass finds one (the SAT and arithmetic passes do); otherwise the open goal and its facts, in the form [`RATTLE_ADOPTION_CANDIDATES.md`](RATTLE_ADOPTION_CANDIDATES.md) RA6 proposes |
| Proof steps | `ghost(lemma(...))` | `assert_by` and `calc` (§9) are needed sooner: the search is weaker than Z3, so an author splits a goal more often |
| Erasing a proved check | | none until KE (§11.2; it read "until S6b, after K6"): every check stays in the binary. `--proved-checks` and `proved_checks` are deleted at K0 and return with KE, with `keep` as the default until S6b |

## 5. Steps

A step is a target, not a gate, as in `plans/ROADMAP.md`. *Amended 2026-12-24: §11.2 adds the steps between KS
and K6 (KY, KR, KE, KE2) and says what is left of K4 and K5; where a row below differs from §11, §11 is the later
one.*

| Step | What | Gate | Target |
| --- | --- | --- | --- |
| K0 | **Z3 leaves the product, and `yo verify` with it.** `check`, `compile` and `build` neither fetch nor call a solver. Deleted: the `verify` subcommand with its report, `--format json`, `--explain` and `--write-baseline`; `--solver-path`, `--rlimit`, `--require-solver`, `--solver-notice`, and `YO_Z3_PATH` as something `yo` reads; `build.verify`; `--proved-checks` and `proved_checks`; `yo init`'s `spec/` scaffold; the release pipeline's Z3 (`solver.yml`, `scripts/build-static-z3.sh`, `scripts/solver-smoke.sh`) and the installers' mention of it; `scripts/verify-fixtures.py`; the CI jobs `guard-elision`, `verify-src` and `spec-src`, the last being one of the two `check --require-solver` gates. Converted: the fixture sweep and the runs over `std/spec`, `std/collections` and the laws battery become `tests/internal/verifier*.test.yo` tests under `YO_TEST_Z3=1`, in the one job that installs Z3. Kept, reachable from those tests only: `vc.yo`, `terms.yo`, `encode.yo`, `z3.yo` and the verdict code. Every clause that can run is asserted; a clause that cannot is counted `unchecked`. The manual, the pack and `AGENTS.md` say what a contract is: a run-time check, and that no command proves in this release. K0 publishes the assert sites' counts and sizes (§8, question 7) | the CLI goldens; the oracle's tests green in CI; no solver flag and no `verify` subcommand in `yo`; no `z3` in a release bundle | v0.2.92 |
| K1 | Big naturals in std | property tests against a second implementation in CI | v0.2.92 |
| K2 | The kernel passes the arena's suite: every invalid proof refused, every valid one accepted. The suite is a download of 11.9 MB (2026-12-20) and needs no Lean on the box. The export is NDJSON (`lean4export`'s `format_ndjson.md`, 3.1.0): a natural literal is `natVal`, a JSON string, read as decimal (the schema does not state the base), through `BigNat.from_str_radix`; the format "is still in flux" (its issue #3) | the suite, in CI, pinned by the tarball's hash and date: every invalid proof refused by a verdict (a crash or a timeout of Yo's kernel is a failure, not a refusal), every valid one accepted, the corner cases reported outside the gate. A nightly job follows the arena's head | v0.2.93 |
| KS | **The spike: a thin slice of K4 and K5, before K3.** The propositions of the valid fixtures' obligations in the quantifier-free integer and bit-vector fragment, and one pass, linear integer arithmetic with a wrap read as a remainder. It answers whether the search can carry the product before more is spent on the kernel's speed | the counts below, per fragment, published, with each rule written before the run | v0.2.94, ahead of K3 |
| K3 | Lean core, then Mathlib, checked from Lean's export; the kernel entered in the arena. *Tried early on 2026-12-30: all 223,497 declarations of Lean's core are accepted ([`KERNEL_LEAN_CORE_TRIAL.md`](KERNEL_LEAN_CORE_TRIAL.md), and on 2026-12-31 all of Mathlib, 820,384 constants, by the kernel of v0.2.99, and on 2027-01-01 by the whole `yo` of that source (§5 there). The nightly job and the entry in the arena are open).* The slice of Lean core that KS's propositions name is checked first, for KS | a nightly job; time and memory published beside the official kernel's on the same pinned export (its version named); the axioms the export uses, from a census, with any beyond `propext`, `Quot.sound` and `Classical.choice` reported as `assumed()` is; mutants of valid exports judged as a second checker judges them | v0.2.94, after KS, beside the freeze; v0.3.1 if it slips |
| K4 | Obligations as Lean propositions; a term written by hand closes the first ones. It starts with a table written before the encoder: each sort of the VC IR (`SeqS`, `FunS`, `ArrS` as `Set` and `Multiset`, byte strings, `Uninterpreted`), the Lean type it becomes and the lemmas the passes will need, one row per ghost collection, and the Lean operations that have C's truncating division and remainder (K-D6). A clause that calls a function with a contract is never proved from that contract until the call is shown to return: it stays an assert ([`VERDICTS-129`](../verdicts/VERDICTS-129-written-specs-without-a-solver.md)). `encode.yo` stays beside it until K6 (K-D12). `yo` can write an obligation and its term in Lean's export format (`yo check --lean-export <file>`, which changes no verdict), for a second check by another checker (§4). The kernel path runs behind an internal harness, and no build's result depends on it before K6 (K-D7) | each `tests/spec` fixture has its proposition, `spec-seq`, `spec-set`, `spec-multiset` and `spec-str-bytes` included; the kernel accepts a hand proof of the simplest, and so does a second checker of its export | from v0.3.2, ends in v0.3.3 |
| K5 | The search passes, in the order of §6's shares: arithmetic and congruence, then bit-vectors, then quantified array facts. From the first `ok`, a function the kernel path calls proved keeps its asserts, so an assert that fires on one in a test is a fault of the walk, the encoder or the kernel. K5 decides how a call inside a clause is shown to return | the parity count against `tests/spec/z3-final-outcomes.tsv` only rises: the share of its non-vacuous `ok` rows the kernel path proves, per fragment; no negative fixture is proved; no assert of an `ok` function fires | after K4 |
| K6 | **Parity, and the builds prove.** Every `ok` fixture row of the record is proved by the kernel path, with added proof steps where the search needs them, and every `refuted` one is refused. The same change puts the kernel path in `yo check`, `yo compile` and `yo build` under S6a's rule (a clause nothing runs must be proved again, so `unchecked` ends), and `yo check` takes `--report`, `--format json` and `--explain <fn>` (K-D7). **Z3 leaves CI in the same change** (K-D12), on §11.6's two conditions: each fixture function's last outcome is recorded in `tests/spec/z3-final-outcomes.tsv` (with `std/spec`'s and `std/collections`'), the parent commit is tagged `z3-final`, and `src/verifier/z3.yo`, `encode.yo`, the verdict code, the solver-dependent tests and the CI job's Z3 step are deleted | the count at 100% in one complete run on its commit (it read "for a week"; `AGENTS.no-soak-time`); §11.6's two conditions; an author's way out is there (§11.2) | v0.3.4 |
| after K6 | Written specs by default (DEFAULT_ON_VERIFICATION S6d, on its conditions T1 to T3); proved by default (PROVED_BY_DEFAULT S7), on the kernel path. Erase by default (DEFAULT_ON_VERIFICATION S6b) left this row on 2026-12-24: it has its own gates and does not wait for K6 (§11.2) | their own gates | S6d v0.3.5, S7 v0.3.8 |

**K1 as built (branch `v0292/k1`, 2026-12-21).** `std/big-nat` holds `BigNat`, a natural with no width: base 2^32
limbs, least significant first, no leading zero limb, so `==` compares limbs. The surface is the kernel's list.
It has `add`, `sub` (traps below zero), `checked_sub`, `saturating_sub` (`Nat.sub`), `mul`, `div_rem` (a one-limb
pass, then Knuth's Algorithm D), `div`, `rem`, `checked_div`, `checked_rem` (`/` and `%` by zero trap), `pow(u32)`
by squaring, `gcd` by Euclid, `shl` and `shr` by an unbounded `u32` count, `and`, `or`, `xor`, `cmp` and the
operators. It reads and writes text in radix 2..=36 (`from_str_radix`, `to_str_radix`, `FromStr`, `Display` under
the integers' format spec, `Debug` in decimal), and converts to and from the ten integers (`From`, `TryFrom`,
`TryInto`, concrete impls: a method call finds no impl whose type variable is only in the trait's argument). It
implements `Eq`, `Ord`, `Hash`, `Clone`, `Default` and `One`, is `Send` and `Sync` by structure, and is not `Copy`.
Every algorithm is a loop; nothing recurses. Nothing the kernel needs is private, and nothing is public only for
the kernel.

The gate is property tests against a second implementation. `scripts/big-nat-oracle.py` (stdlib only, seeded
`getrandbits`) writes `tests/fixtures/big-nat-oracle-cases.yo`: 1,568 rows of operands and CPython's answers,
covering edge values, Knuth D's add-back inputs and seeded pairs of up to 2,048 bits. `tests/big-nat-oracle.test.yo`
runs them, and CI's `tree-hygiene` job reruns `--check`, so every battery recomputes the expected values.
`tests/big-nat.test.yo` holds the named cases and about 1,700 seeded identities that need no oracle.
`std/big-nat.test.yo` holds the canonical form after every operation. Breaking the carry in `add`, the borrow in
`sub`, the high half of a limb product, Knuth D's add-back, the leading-zero trim or the limb-boundary shift each
fails the named oracle test.

The compiler is `BigNat`'s first user: every `comptime_int` fold computes on it, so a compile-time integer is exact
at any size below `2^65536` ([`VERDICTS-126`](../verdicts/VERDICTS-126-comptime-int-unbounded.md)).

The arithmetic is validated, not proved. Each inherent function carries one cheap `ensures`, a run-time assert
(`yo verify std/big-nat.yo`: 30 `runtime-checked`, 69 trait members, none unspecified). The clauses are stated on the
limb list and the `Eq`/`Ord` operators, because an observer over `&BigNat` such as `is_zero` is outside the
verifier's subset and so owes a spec of its own. The design questions of the lane's brief closed as recommended:
the name `BigNat`, the two traps, the exponent `u32` with no cap, radix 2..=36, `ParseIntError` reused, a scanner of
its own, and no `FromIntLiteral` (registry row `PROOF_KERNEL.K1-bignat-surface`). The E0401 hint for `BigUint`,
`BigInt` and `BigInteger` is a small lane of its own after K1 lands, because it changes `src/`.

**K2 as built so far (branch `v0293/k2`, 2026-12-22).** `yo kernel check <export>` (exit 0 accepted, 1 refused, 2
not judged, 3 accepted in part) judges every kind of declaration of format 3.2.0: definitions, theorems, axioms,
opaque constants, the quotient, and inductive types (mutual and nested too), whose flags, recursors and computation rules are derived and
compared with the exported ones. `scripts/kernel-arena.py` is the gate over the arena's suite, pinned by hash, and
the job `kernel-arena` of `test.yml` runs it. The arena replaces its tarball under one name, so the job takes a copy
that does not move, the asset of the data-only release `kernel-arena-2026-12-21` (Apache License 2.0, with its
attribution). The copy leaves out eleven speed tests that transcribe a paper's examples: 239 valid and 216 invalid
exports remain, and `kernel-native.test.yo` counts the judgements for the cases they measured. `kernel-arena.yml`
judges the arena's own file every night. The same job alters valid exports (`scripts/kernel-mutants.py`), where the right verdict is
known without another checker.

**Computing on naturals is earned (row `PROOF_KERNEL.K2-earned-nat`).** Lean's kernel computes `Nat.add` and the
others by name and trusts the file for what they mean. This kernel first shows, by conversion and without
computing that operation, that the definition in the file satisfies the equations that determine the operation. An operation that does
not is an ordinary definition, so a forged prelude is checked as it is written. `Nat.gcd`, `Nat.land`, `Nat.lor` and
`Nat.xor` recurse on a well-founded measure: for them the check first shows that the recursion unrolls, and then that
its body is the operation's. A byte-array literal has a type only
when `List.nil`, `List.cons`, `Array.mk`, `UInt8.ofNat` and `ByteArray`'s constructor have the types they have in
Lean, compared exactly: none depends on a value, so the data of every literal has its type. A string literal means
`String.ofList` of its characters. It has a type under the same condition, on `Char.ofNat` and `String.ofList`, and its
text is not looked at for that. That its first field is its bytes depends on what `String.ofList` does, so the kernel
shows it for a literal when a reduction asks for the field, and refuses the proof when it does not hold. So a literal is
notation for a term whose type was checked, and whatever the constants do, a proof with literals is a proof with those terms in their place.
Two literals with different texts may be found unequal although the terms behind them are equal, under another `String.ofList` than
Lean's. That can only refuse a proof: no rule of the kernel accepts something because two terms differ.
With `--axioms`, `propext`, `Classical.choice` and `Quot.sound` are compared with what they state in Lean, and so are `Eq`, `Iff`, `Nonempty` and `Quot` under them.

**No constant gets a meaning from its name (row `PROOF_KERNEL.K2-no-meaning-from-a-name`).** Where the kernel treats a
name specially (`Nat` and its operations, the constants under a byte-array or string literal, `Eq` under the quotient,
and `propext`, `Classical.choice`, `Quot.sound` under `--axioms`), it first compares the file's declaration with the
one meant. Otherwise the constant is an ordinary declaration, or the literal or the axiom is refused. Any other name
in an `--axioms` list bounds the name, not the statement.

*How this was tested.* A soundness review on 2026-12-23, in two rounds with 266 hand-made exports, found that the
first form of the byte-array rule, which checked one sample literal, accepted two proofs of `False` with no axiom over
a forged prelude; a third, through a string literal, was found while fixing it. All three are refused now and are CLI
cases, with the forged axioms and the review's other useful exports (`kernel-check-forged-prelude`,
`kernel-check-axiom-names`). With that fixed, the kernel refused every export we built that proves something false
from no false axiom (an accepted file rests on the axioms the report lists), and every export Lean's kernel refuses
except three kinds we accept on purpose, none of which proves anything false:

- *A file with only some of the four quotient constants.* Lean adds them together and needs `Eq` first; here each is
  judged on its own, and `Quot.lift` needs `Eq`. A subset states nothing false: each constant has exactly the type
  Lean gives it, and the reduction of `Quot.lift` needs `Quot.mk` and `Quot.lift` themselves.
- *An annotation (`mdata`) around a constructor's result type.* Lean wants the type itself there. The reader removes
  every annotation, so the constructor that is judged is the one without it.
- *A true statement about a forged operation on naturals.* With `Nat.add := fun a b => a`, `2 + 2 = 2` holds as the
  file is written. Lean computes 4 by name and refuses it, and accepts `2 + 2 = 4`, which is refused here.

Ill-typed `unsafe` and `partial` declarations are not looked at, and such a file exits 3, never 0; nothing safe may
refer to one. No Lean binary was run at any point: what Lean's kernel does is read from its source.

Two facts differ from the row above, read from the arena on 2026-12-22. The suite and `lean4export` moved to format
3.2.0 and to the theory of Lean v4.38.0-rc1 (Lean issue #14977): each inductive type carries five flags that a kernel
validates, byte arrays have literals, two unit-like values are equal, and `Acc` no longer eliminates into `Type`.
The tarball of 2026-12-21 (sha256 `c409eb8119054fc76bf4bd2606f20fc73f775c7c2a560e8783a2836644555d8f`, 12,435,985
bytes) holds 248 valid and 218 invalid exports, and not the 11 corner cases. The rule book is `src/kernel/*.cpp` at
that Lean tag. Only that theory is implemented: a 3.1.0 file is read, and an inductive type in it, which has no
flags, is not judged (row `PROOF_KERNEL.K2-dialect`). A limit of this kernel (depth, steps, the size of a numeral) is "not judged" and never a yes.

**The order as it came out.** The maintainer asked on 2026-12-19 for the checker "to be implemented and verified before
v0.3.0". K2 and KS were; K3 moved behind K4 (VERDICTS-128 Q6) and is planned for v0.3.4. None of them gates v0.3.0.

**The spike (KS), and why it goes before K3 (maintainer, 2026-12-19; amended 2026-12-21 after issue #2597).** K3
is the milestone that shows, and K5 is the one the product depends on: §7's first risk is a search that stalls,
and a kernel that checks Mathlib says nothing about it. KS is, by *estimate*, one to two weeks of work on top of
K2. Its denominator is two sets, counted apart: the obligations of `tests/spec`'s valid fixtures, which are small
tests of the walk's rules, and the obligations the walk emits over std, which is the product. KS's harness is an
internal test and may ask Z3, while it is in CI, which of them hold. Each count is given per fragment:
quantifier-free linear, quantifier-free bit-vector with and without a product of two variables, and quantified
array.

1. the share the pass decides, with no term;
2. the share for which it writes a term that the kernel accepts;
3. the wall time of the pass.

*Judgment*, fixed here before the run, on std's obligations in the quantifier-free fragments: if the pass
decides half or more, K5 goes on as planned. If it decides under a quarter, the question of a
certificate-producing solver as a search aid (§7, "What would change it") is put to the maintainer then, and not
after a flat quarter. Between the two, K5 starts with the pass that the undecided obligations most need. The
fixtures' share is published and decides nothing: a linear pass should close most of them. §3's `sum_to` is
beyond KS's pass (a polynomial identity, a case split on parity, a bound on a product) and is counted as
undecided. KS's code is kept: it is the first of K4's encoder and of K5's passes. Where KS and K3 compete for a
release, KS goes first.

**KS as built (branch `v0294/ks-spike`, 2026-12-25).** `src/verifier/lean/` takes a `VcQuery` and nothing of the walk:
`Prover.shipped(path)`, then `prove(&query, limits)`, which answers `Proved(prop, term)` or `NotProved` with "not
encoded", "open" or "refused". Internal tests alone reach it; no command changes.

- *Proof by reflection.* The search writes a certificate (case splits, cuts, and sums of facts with integer factors). A
  checker of certificates and the proof that it is sound are a Lean file of ours, `scripts/lean-slice/Yo/Lia.lean`, which
  the kernel checks like every other theorem (K-D4). The proof term applies that theorem, and the kernel evaluates the
  check. The axioms are `propext`, `Classical.choice` and `Quot.sound`.
- *The proposition* is `∀ x.., p1 = true → .. → g = true` over `BitVec w` and `Bool`, each operator the function of Lean core
  with SMT-LIB's meaning. A datatype is taken apart into the number of its constructor and its fields. An element of an
  array and the result of a function without a definition are variables: that loses proofs and makes none. A quantifier in
  a goal is not encoded, and one in a premise says nothing.
- *The premises.* An obligation over YIR has up to thousands of premises and few of them matter. The pass first takes
  those near the goal (the definitions of what it names, and the facts about nothing else), then one step more, then
  all, and it replaces a variable that a premise defines by its definition. What follows from fewer premises follows
  from all, so the choice can lose a proof and makes none.
- *The pass*: simplex over exact fractions, a wrap as an integer unknown, and cuts from the lattice of the bounds that a
  solution meets (a parity conflict has no other end). Limits are counts of cases, pivots, nodes read, kernel steps and
  terms.
- *The full export* is 21.7 MB, 3.4 MB with gzip: 2,240 theorems, 1,202 definitions, 110 inductive types.
  `scripts/lean-slice/export.sh` makes it from a pinned Lean 4.38.0-rc1 and compares its sha256 with the recorded one. Opening
  it took about 13 s on a loaded machine, since every theorem is checked: lane KL's first number. `emit.yo` lists the 45
  names of Lean core that propositions and terms name (`CORE_NAMES`).

The counts, by the rules at the head of `tests/internal/verifier-lean-count.test.yo`, over the 663 obligations of the
valid fixtures. The last column leaves out what the walk's simplifier had closed.

| Fragment | Obligations | Encoded | Decided | Accepted by the kernel | Accepted, not closed by the walk |
| --- | --- | --- | --- | --- | --- |
| linear | 333 | 333 | 332 | 332 | 261 of 261 |
| shifts and bitwise | 7 | 7 | 7 | 7 | 5 of 5 |
| product of two values | 14 | 14 | 8 | 8 | 3 of 9 |
| constructors | 148 | 148 | 148 | 148 | 115 of 115 |
| quantifier, array or function | 161 | 121 | 102 | 102 | 99 of 158 |

The one linear obligation left open does not hold (Z3: `sat`; its fixture expects that). Every accepted obligation is
`unsat` for Z3 (N3), in the negative fixtures too.

**The judgment on std: more than half, so K5 goes on as planned.** The population is KY's obligations over every lowered
body of std, generic functions once per instance: 3,573 (2026-12-25). Three more were refused for their size and seven
stand in suspending bodies; neither are counted here. The same graph went to the pass and to Z3 (20 s each).

| Kind | Obligations | Accepted by the kernel | Open, Z3 `unsat` | Open, Z3 `sat` | Open, Z3 timeout |
| --- | --- | --- | --- | --- | --- |
| overflow | 2,458 | 1,480 | 19 | 907 | 52 |
| shift | 266 | 213 | 2 | 51 | 0 |
| bounds | 257 | 246 | 0 | 11 | 0 |
| division by zero | 249 | 199 | 0 | 50 | 0 |
| `ensures` | 173 | 25 | 0 | 148 | 0 |
| `requires` at a call | 167 | 65 | 0 | 102 | 0 |
| `assert` | 3 | 0 | 0 | 3 | 0 |
| all | 3,573 | 2,228 (62.4%) | 21 | 1,272 | 52 |

- By fragment: linear 1,477 of 2,215, shifts and bitwise 656 of 1,148, a product or quotient of two values 95 of 210. In the
  linear fragment nothing that Z3 calls `unsat` stays open.
- No accepted obligation is `sat` (N3). For 14 of them Z3 gave no answer in its 20 s.
- **What stays open is mostly not the search's.** `sat` says that the obligation does not follow from its premises: a loop
  without an invariant, memory, a callee without a clause. More facts from KY close those, not another pass. It is "not
  proved" and never "refuted".
- What the pass itself lacks is 21 obligations: 12 need bit patterns (`1 << n` against zero, a population count, `x & -x`) and
  9 a product or quotient of two values. A bound on a product from the bounds of its factors is no bit pattern but one
  more fact of the certificate, so it can come before §11.8's pass 4.
- Time: 1,393 s of one core on a loaded machine for the 2,623 distinct texts, 0.1 s at the median, 2.2 s at the 95th
  percentile, 33 s at most.

**The ceiling (after K4's first propositions, before any K5 pass beyond KS's).** Lean's own automation (`simp`
over a lemma set, `omega`, `grind`, `bv_decide`) is run over the obligations as an offline producer of terms,
and the kernel checks what it returns, refusing a term that rests on `sorryAx`. The share it closes, per
fragment, is the most a search in Yo can reach without a new idea, and it covers the quantified share before a
pass for it exists. It is a measurement: it runs where Lean is installed, and no build and no gate depends on it.

**What "verified" means at v0.3.0.** Validated: the arena's suite, Lean core and Mathlib checked with the same
verdicts as Lean's own kernel, and the kernel entered in the arena beside the others. It does not mean proved
sound. A soundness proof of the kernel is rung PK of [`PROVEN_CORE.md`](PROVEN_CORE.md) §6, which has no release:
no step here waits for it, and until it exists the kernel's nets are N1, N5 and the arena. The kernel is also not
proved in that window: after K0 its own contracts are run-time checks, like the rest of `src/`.

**Why Z3 stays in CI until K6, as tests only (K-D12).** Z3 is called by `tests/internal/verifier*.test.yo` and
`prove-yir*.test.yo`, in-process, under `YO_TEST_Z3=1`, in one job, and by nothing else: no command, no flag, no
script. It judges the generator's obligations (N2) and the Lean encoder's (N3) while the search is weaker than it is, and
it checks the clauses that cannot run in the three places above. On 2026-12-21 the maintainer had set its exit at K4,
because the walk of the tree would have had to stay encodable while it was reshaped for Lean; the generator over YIR
took that reason away. What leaves at K6, and whether a nightly run stays after it, is §11.6's last paragraph.

K0's order with S6a. S6a lands in v0.2.91 as planned. After it a run with no solver already passes, "with G6's
one line" (DEFAULT_ON_VERIFICATION D17), so no build changes its result at K0. What changes is that no build proves: D17's "must be proved" becomes the `unchecked` count in every build until K6. What K0 stops
is the work that only a solver in every build needed: the G3 overhead work, solver distribution past what exists,
PROVED_BY_DEFAULT's stage A measures of `rlimit_used` and `brittle`, and the lemma-trigger tuning of T1 and T4.

## 6. What the search has to reach

*Amended 2026-12-24: the order of the passes is §11.8's, from a census of the written clauses.*

Of 371 real queries, about 63% were quantifier-free bit-vector problems and about 31% quantified array
invariants ([`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md), addendum of
2026-11-04). *Judgment:* most of the first share is overflow, index and division checks, which are range facts
that integer arithmetic decides with a short term once the wrap is read as a remainder (an index bound and a non-zero divisor are linear; the overflow of a product of two variables is not); the rest is bitwise code
and needs the SAT pass. The second share needs instantiation and a lemma library over `List` and `Array`, which
Lean core and Mathlib supply once K3 holds.

Reach is a separate limit that this plan does not move: 95.3% of the std functions the walk enters are outside
its subset before any query ([`VERDICTS-104.md`](../verdicts/VERDICTS-104.md) `:36`). The subset grows by the
walk's own work ([`VERIFIED_FOR_LOOPS.md`](VERIFIED_FOR_LOOPS.md), [`SELF_VERIFICATION.md`](SELF_VERIFICATION.md)'s
levers), with the kernel path or without it.

## 7. Risks

- **A long time with no proof in the product.** *Estimate:* K2 is about two weeks; K5 to K6 is quarters. Until
  K6 a contract is a run-time check, and 0.3's claim says so. What is lost in between is small today: of std's
  86 `ok` functions 81 are vacuous (VERDICTS-104 `:36`).
- **A new kernel has holes.** AnTT's record is 591 wrong yeses in three months, 4 of them proofs of false in the
  main kernel ([`RATTLE_ADOPTION_CANDIDATES.md`](RATTLE_ADOPTION_CANDIDATES.md) §0, §13). The answer here is that
  the theory is not new: the arena's 98 invalid proofs, Mathlib as a corpus, and the arena's other checkers of
  the same input are the nets, and K2 and K3 are gated on them. The other checkers are not 49 independent
  ones: several are ports of one another.
- **The search is weaker than Z3.** More proof steps per function, and a proof takes more attempts. KS measures
  it early, K5's parity count is the measure after that, and K6 does not happen while it is short.
- **The asserts cost run time, and erasing them waits for KE** (it read "for K6"; §11.2). An `old(...)` keeps a
  copy, and an `invariant` that can run runs once more than its loop has turns. No plan records what that costs (A: grepped DEFAULT_ON_VERIFICATION,
  SAFE_MODE_5B_VERIFIED_GUARD_ELISION and PROVED_BY_DEFAULT for a measurement). K0 measures it (§8, question
  7).
- **The generator of obligations is trusted.** Of the 35 false proofs on record on 2026-12-24, 19 came from the walk of
  the tree that it replaces (VERDICTS-136), and the new one had one of its own by 2026-12-29 (a callee that writes through a raw pointer of its own). Z3 judges
  its obligations until K6. After K6 the nets need no solver (§11.6, last paragraph).
- **Bit-vector goals by certificate are large.** Lean's own procedure trusts its compiler for that step
  (`ofReduceBool`). Yo's choice is in §8.
- **Lean stays a tool of the build for mathematics.** Its exporter and elaborator produce what the kernel
  checks. They are not trusted, and they are a dependency of K3's job, not of `yo`.

**What would change it.** K2 failing the arena's suite after a second attempt, or Mathlib not checked within
four times the official kernel's time and memory: then the kernel is taken from an existing checker instead of
written. K5's parity count flat for a quarter: then the question of a certificate-producing solver as a CI-only
search aid is reopened, with the kernel still the judge. The "four times" is against the official kernel's
version, time and memory on the same pinned export, measured in K3's job and published with it.

## 8. Open questions, with recommendations

1. **Where does the kernel live, and what is its command?** *Recommendation:* `src/kernel/`, with
   `yo kernel check <export>`; the big naturals go in std, because programs want them too. That is `yo kernel`'s
   one job: it reads a Lean export and never Yo source, and it is not how a Yo program is proved (K-D7). It
   records the exporter's and Lean's versions from the file's first record and refuses a format it does not know.
2. **How is a bit-vector goal certified?** By a SAT certificate that the kernel checks by evaluating a checker
   written as a Lean definition (Lean's own `bv_decide` does this with an LRAT checker in its library; K3
   confirms it is in the pinned export), or by a checker in Yo that is trusted. *Recommendation (amended
   2026-12-21, issue #2597):* the Lean definition first. Then only bit-blasting and the SAT search are Yo code,
   and neither is trusted. It needs fast evaluation in the kernel, which is measured before the pass is built and does not
   wait for K3 (§11.8). A trusted checker in Yo is
   the fallback only if that measurement rules the first out, and it is the maintainer's decision, because it
   amends K-D1's "the only trusted prover code"; a goal closed that way has no term, is counted on every result
   as `assumed()` is, and a second checker sees an axiom there (§4).
3. **Can a Yo `lemma` cite an imported Lean theorem?** *Decided 2026-12-29 (`PROOF_KERNEL.way-out`, §11.2):* yes, as
   recommended: a `lemma` with no body whose statement the compiler shows to be the theorem's. It is the one place a
   proof is written in Lean. It comes with K3 in v0.3.4, because the kernel checks the theorem's own proof first.
4. **Is Lean's export of Mathlib built in CI or fetched?** *Recommendation:* built in a nightly job from a
   pinned Mathlib commit and cached by its hash; nothing in `yo build` depends on it.
5. **Does the search write terms directly, or certificates that a small trusted step turns into terms?**
   *Recommendation:* terms. A second trusted translator is what K-D1 exists to avoid.
6. **How large is the slice of Lean core that `yo` ships, and is it checked on every machine?**
   *Recommendation:* only the declarations the encoder and the passes name, with what they depend on; checked
   once per installed version and cached by its hash, so a wrong slice is refused where it is used and not only
   where it was made. *Decided 2026-12-25 (K-D15): 1.2 MB; its definitions are checked in every process, its 32
   theorems are taken by the file's sha256, and nothing is cached.*

7. **What do the asserts cost, and does every build keep every one?** K0 publishes what can be counted without
   a timing: the assert sites in the compiler's own C by kind of clause, and the size of the C and of the binary
   with and without them. **Measured 2026-12-22 (partial: sizes and site counts)**, on the K0 branch at
   `0bdea77a56`, x86-64 Linux, `clang -O2`, one stage 2 against another built by a compiler that splices no
   `requires` or `ensures` assert:

   | | with the asserts | without | difference |
   | --- | --- | --- | --- |
   | assert sites, `requires` | 111 | 0 | |
   | assert sites, `ensures` | 1,098 | 0 | |
   | assert sites, `yields`, `accepts`, `completes` | 0 | 0 | |
   | the compiler's C, bytes | 126,096,793 | 125,046,085 | +1,050,708 (0.84%) |
   | the binary, bytes | 22,192,824 | 22,135,216 | +57,608 (0.26%) |

   A site is one check in the emitted C. The run-time cost is not measured at K0 (maintainer, 2026-12-20:
   performance and memory are optimized later), and a measurement there would mislead: std has 9 `ensures` and `src/` few, just
   before a spec becomes mandatory for 8,541 functions (issue #2597, finding 4). It is owed during the sweep of
   std, on a hot module specified at full density, split by kind (`requires`, `ensures`, the copies `old`
   keeps). *Recommendation:* no setting that drops a kind of check is decided before that measurement. K-D2 stands:
   every clause that can run is asserted in every build. A `requires` and the guard of a partial operation stay
   in every build whatever the numbers say, because they are what a caller's mistake meets.

## 9. What carries over from the two retired plans

[`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) (the ranked path of 2026-11-04) and
[`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) (the tier model of 2026-10-08) were written for
Z3 and are archived with this decision. Their items, each with what becomes of it:

| Item | From | Under the kernel |
| --- | --- | --- |
| E1: `assert` assumes what it proved | the direction's item 1 | landed (#1764); stays |
| E2: `assert_by(P, { … })`, a scoped proof whose facts are dropped except `P` | item 4 | stays, and is wanted at K5: it is how an author hands the search a smaller goal |
| E7 `assert_forall`; T3 `calc`, a chain in which each link is its own obligation | item 7; the tier plan's §5 | stay |
| T2-lite: induction tried for a lemma before giving up, with the `requires` that name the recursive function reverted into the schema | item 6; the tier plan's §4 | stays, as a search pass |
| T1: lemmas shipped in `std/spec/` for the collections' frame and update facts | the tier plan's §3 | stays, and does not depend on the prover. After K3, Lean core and Mathlib supply many of them through §8's question 3 |
| Lemma scoping: an explicit opt-in per function or module, and one curated default group | item 3; [`RATTLE_ADOPTION_CANDIDATES.md`](RATTLE_ADOPTION_CANDIDATES.md) RA5 | stays: it is the lemma set a rewriting or instantiation pass may use |
| B4: the evals corpus, before any automation is tuned | item 2; [`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md) | stays, and measures what §7 fears: more attempts per proof |
| E3: an integer-lifted assertion | item 5; RATTLE RA17 | decided again at K5. With K-D6 the arithmetic pass already reads a wrap as a remainder; a spec-level integer may still be wanted for nonlinear facts |
| T4 (trigger observability), F4 (named assumptions for unsat cores), the `rlimit` measures | item 3; the tier plan's §6 | stop with Z3. Their purpose survives in another form: a proof term names every lemma instance it used |
| Lean export behind a trigger; an external audit oracle | item 9; the tier plan's §8 | absorbed by K4: an obligation is a Lean proposition |
| Proof certificates checked by a checker written in Yo | the tier plan's §8 | absorbed by K-D1 |
| Verified unsafe std: `ArrayList`'s raw-buffer bodies proved | the tier plan's §8 | parked as before |

**The non-goals they held.** Three stand:

- **A tactic language inside Yo.** The test is the direction's: "a mechanism is a tactic if it exposes a proof
  state, has proof-step combinators, or lets users define proof procedures. A choice from a closed set of
  whole-obligation passes is an annotation." K5's passes and the proof steps above pass it. Why3-style
  transformations and Meta-F\* fail it.
- **A second prover for an author to learn.** The kernel path is the one prover; CI's Z3 is an oracle until K6,
  reached only by the tree's tests, and nobody writes for it.
- **Mandatory termination** for a function that runs (FORMAL_VERIFICATION D12).

Four are reversed or reopened: a self-hosted prover (K-D1); Mathlib (K-D4: checked, and a source of lemmas after
K3); importing a theorem proved outside the compilation (§8's question 3, where the kernel checks what is
imported, which is the condition the tier plan set for it); and compiler-trusting decision procedures, which
§8's question 2 weighs for bit-vectors.

**What the archive keeps that this plan does not repeat:** the direction's §3, the evaluations of models writing
proofs in Dafny, Verus and Lean, and its table of low-level languages with prover support; the tier plan's §2,
the measured baseline of the lemma layer.

## 10. Checking Mathlib: the workflow (K3)

Lean compiles Mathlib's source into kernel declarations. Its exporter writes them to a file, and the kernel in Yo
reads that file and checks every declaration again by Lean's rules, on its own. Nothing is translated.

```text
Mathlib source (.lean)
   │  Lean's elaborator: tactics, type classes, notation. Not trusted: what it produces is checked below
   ▼
compiled declarations
   │  Lean's exporter: one JSON record per line, for each name, universe level, term and declaration
   ▼
mathlib.ndjson
   │  yo kernel check: for each declaration in order, is its type well formed, and does its body have that type?
   ▼
accepted: N declarations, on the axioms listed        or        refused: the first declaration that fails, and why
```

The steps, as the nightly job runs them:

```sh
# 1. A pinned Mathlib commit and the Lean toolchain it names.
git clone https://github.com/leanprover-community/mathlib4 && cd mathlib4 && git checkout <pinned commit>
# 2. Mathlib's compiled files, fetched from its cache. Building them instead takes hours.
lake exe cache get
# 3. The export of the module `Mathlib` and everything it depends on, Lean core included.
lake env lean4export Mathlib > mathlib.ndjson
# 4. The check. The three axioms are the ones Mathlib uses; any other is refused.
#    `sorryAx`, which Init declares and nothing uses, is reported apart and not refused.
yo kernel check mathlib.ndjson --axioms propext,Quot.sound,Classical.choice
```

Step 3 follows `lean4export`'s README, which runs the exporter's built binary under `lake env` with the module
names as arguments. That exporter "has been merged into core as of Lean release v4.35.0", so the pinned
toolchain decides which of the two is called, and by what path. Step 4's command and flag are this plan's
proposal (§8, question 1). The axiom list is not assumed: K3's job takes it from a census of the pinned export,
and an axiom beyond the three (`Lean.ofReduceBool`, if `native_decide` is used) is reported, not passed.

**What a pass says.** Every declaration in the file has a well-formed type, and every definition and proof has
the type it claims, by the rules of Lean 4's theory, using only the listed axioms. A proof that Lean's own
kernel accepted by mistake is refused here unless Yo's kernel has the same fault.

**What it does not say.**

- That a theorem states what its name suggests. The statement is read by a person or a model; the kernel prints
  it from the export for that purpose.
- That the export is the whole of Mathlib, or of the source one has in mind. The exporter is trusted to write
  what Lean compiled. The job pins the commit and publishes the count of declarations beside Lean's own.
- That Yo's kernel is right. Its nets are the arena's suite of invalid proofs, the same file checked by the
  other checkers with the same verdict, and K3's rule: same verdicts as Lean's kernel, on every declaration.

**The measure.** The Lean Kernel Arena runs each registered checker on the same exports (`init`, `std`,
`mathlib` and the suites of invalid and corner-case proofs) and publishes the verdict, the time and the memory.
A checker is registered by a file that names its build and run commands. Entering Yo's is K3's last task, and
its row there is the public record of this step.

## 11. Prove and erase, in stages (2026-12-24)

Decided by the design adviser on 2026-12-24, on the maintainer's question of that day ("When will we make it
checked and erased at compile-time ... can we plan and implement that support as soon as possible?"). The reasons,
the measurements and the list of what the maintainer may overturn are
[`VERDICTS-136`](../verdicts/VERDICTS-136-prove-and-erase-in-stages.md). Where this section and §1 to §8 differ,
this section is the later one; the rows it amends say so.

### 11.1 The decisions

| # | Decision (adviser, 2026-12-24; the maintainer may overturn) |
| --- | --- |
| K-D8 | **A build proves what it can before parity.** From step KR, `yo check`, `yo compile` and `yo build` prove the checks they can and say how many; an unproved check stays in the binary. K6 (parity) gates only the rules that fail a build on what is *not* proved: D17's "a clause nothing runs must be proved" and proved by default (S7). It amends K-D7's "enters them once, at K6" |
| K-D9 | **Obligations come from YIR.** A generator over YIR's statements (step KY) emits one obligation per `check` statement, as VC IR (`src/verifier/terms.yo`). `vc.yo`'s walk of bodies takes fixes only from 2026-12-24 and is deleted when KY reproduces its record on the fixtures; that is LOWERED_IR's L9, moved from "after K6" |
| K-D10 | **Erasure is per check, and a premise counts only if something enforces it** (§11.5). A `requires` stays at its function's entry until a call site can choose an unchecked entry (KE2). No setting removes a check in a `yo test` build |
| K-D11 | **A verdict is a function of the obligation, the compiler's version and the target.** Every limit is a count of steps and a constant of the version; no wall clock decides a verdict, so two machines print the same C. A build that erases prints how many checks it removed and the hash of that set |
| K-D12 | **Z3 stays in CI until K6**, as tests only. The Lean encoder is added beside `encode.yo` and both read the VC IR; K4 no longer deletes `encode.yo` or `z3.yo`. It amends K-D2's "until K4" (the maintainer's option B of 2026-12-21). *It reverses the maintainer's decision of 2026-12-21. It stands: the roadmap they asked for on 2026-12-29 has Z3 leave at K6* |
| K-D13 | **KR and KE land during the YIR campaign, v0.2.95 to v0.2.99.** (*Amended 2026-12-25:* it amended a feature freeze, and there is none, `AGENTS.never-freeze`. *Amended 2027-01-01:* KE comes in v0.2.100. Two readers of the rule "what may a call write" found wrong proofs, so the setting waits for a third who finds none.) Neither changes which programs are accepted or what one means, and with the default `keep` the C is unchanged. Neither holds a release of the YIR campaign |
| K-D14 | **An index states its bound as a `requires`** (2026-12-24, on the coverage lane's question). `Index` gains an observer `has_index(self, idx : &Idx) -> bool` with the default `true`, `index` and `index_mut` state `requires(self.has_index(&idx), "index out of bounds")`, and `IndexMut` requires `Index`. std's positional containers define the observer and lose their `if` and panic; a map by key keeps the default. No precondition is inferred from a guard and a panic |
| K-D15 | **A theorem of the slice is taken as a statement, by the file's sha256** (2026-12-25, coordinator, on lane KL's numbers). The compiler proves on a slice of Lean core whose definitions it checks in every process and whose 32 theorems it takes without their proofs. CI checks those proofs with the same commit's kernel and compares the two (§11.7). There is no cache of a checked environment: a user could write to it |

### 11.2 The stages

| Step | What a user sees | Gate | Target |
| --- | --- | --- | --- |
| **KY** | Nothing. `src/verifier/yir/` turns each complete YIR body into obligations, one per `check`. Reached by internal tests only | Under Z3 (`YO_TEST_Z3=1`): no negative fixture of `tests/spec` has every check proved, and every valid fixture `vc.yo` proves is proved, or is listed with the fact KY lacks. The count over std's lowered bodies is published per kind of check and per reason for "not attempted" | done 2026-12-25, internal: under Z3, 2,146 of the 3,566 checks in std's lowered bodies are proved, 1,513 of them through no contracted callee's body |
| **KR** | **The builds report.** `yo check`, `yo compile` and `yo build` end with one line, for example `contracts: 1,840 checks, 412 proved, 1,428 checked at run time; 57 clauses unchecked`. `yo check --report` (with `--format json` and `--explain <fn>`, K-D7's names) lists every check of the package with one status: `proved`, `runs`, `cannot run`. The binary is the same as without it. `yo test` proves nothing and keeps every check. A check whose obligation has a counter-example is not an error: the generator over-approximates, so `--explain` shows it as a counter-example of the obligation | Nets N1 to N6 of §11.6 hold; the proved set of `./std` and of `./src` has the same hash on the Linux box, the Mac and CI, cold and warm; cost published (cold, warm, memory), not a gate | v0.2.98; v0.2.97 if KY and KS both land by about 2027-01-10 |
| **KE** | **Erased on request.** `--proved-checks erase` on `yo compile` and `yo build`, and `proved_checks` in `build.yo` (D14's names; the default is `keep`). A pass over YIR in its `checked` phase deletes each proved `check` with the statements that computed its operand, and the validator runs after it. Erased: `ensures`, `assert` and the guards (bounds, overflow, division, shift). Kept: every `requires` at its entry; every check of a `yo test` build. The summary says `erased 2,913 proved checks (set 9f3a12c4)` | The repair of the false "proved" of 2026-12-29 is on develop (a callee writes through a raw pointer of its own, and the caller kept its facts about that place); one complete run on one commit, after that repair, in which every proved check still runs and none fails (the suites, the examples, the corpora, generated inputs); nets N7 and N8; the compiler built with `erase` passes the fixpoint and `gates_fast.sh` | v0.2.100; v0.3.1 if the gate is not met (v0.3.0 is not held for it) |
| **KE2** | **A proved `requires` is skipped by the call.** A function with a running `requires` is printed with a checked and an unchecked entry. A direct call whose `requires` are all proved under §11.5 calls the unchecked one. A function value, a `dyn` table, a closure, an exported symbol and every C caller name the checked one | KE's, and twin fixtures for each kind of indirect call | v0.3.1 |
| **S6b** | **Erased by default**: `proved_checks` defaults to `erase` outside `yo test` (DEFAULT_ON_VERIFICATION S6b) | G1a, G1b and G2 as restated there: KE in two releases, and `yo test --props` (v0.3.1) run against kept twins with no proved check failing. On the commit that changes the default, net N4 is run whole and finds no wrong proof: the test suite, std's tests and the generated programs, and the planted fault is caught (2026-12-31, issue #3021) | not before v0.3.2 |
| **K6**, then **S7** | Parity; a clause nothing runs must be proved, and `unchecked` ends; Z3 leaves CI. Then proved by default (PROVED_BY_DEFAULT S7) | §5's K6 row; PROVED_BY_DEFAULT's | K6 v0.3.4, S7 v0.3.8 ([`SERIES_0_3`](SERIES_0_3.md) §5) |

K4 and K5 are no longer steps in front of the builds. K4 is what is left of the encoder after KS: the sorts of the
ghost collections, `logic` as Lean definitions, `lemma` as theorems, and `yo check --lean-export`. K5 is the passes
in §11.8's order. Both go on beside KR and KE and raise the count.

> **KR as built (2026-12-25).** `src/verifier/prove.yo` gives one row for each check of a function of the package, in
> each instance: KY's obligation, KL's prover, the kernel's verdict. `yo check --report` prints the rows, `--format json` and
> `--explain <fn>` as named above; `yo compile --report` and `yo build --report` print the line, and `yo build` counts a
> check two artifacts share once. The line says `every check still runs`, because it does.
>
> - A function's own `requires` is a row that `runs`. At a call the callee's `requires` is a row of its own, and can be proved.
> - A `requires` that the kernel proves with no fact at all is true for every argument and asks nothing of a call. It is
>   counted on its own, `nothing to prove`, and neither as proved nor as not proved (coordinator, 2026-12-26). Between #2760 and
>   #2770 every index of a list was such a clause, over a panic in the body, and it had passed for a proof.
> - An `invariant` at the head of its loop has an obligation for each way there, on entry and by each way back (#2790). It is
>   one check, so it is one row, `proved` when every one of them is; the row names the way that is not. KE may erase it only then.
> - A `logic` function and a `lemma` never run, so what their bodies hold (an index, a subtraction) is no check and has no row.
> - A row that is not proved says what the prover does not know. It never says "refuted": the search gives no values, and
>   an obligation can fail on values that no run reaches (§11.5).
> - The set's name is the first 8 digits of the sha256 of the proved rows' ids. An id has the position from the package's
>   root, the kind, the instance's type and the sha256 of the obligation's text, so no absolute path and no clock is in it.
> - The cache holds the answers "not proved" alone (item 2 below). What one may hold, and what a hit costs, is §11.7's.
> - N1 is `tests/internal/verifier-lean.test.yo`; N2 and N3 are `prove-yir*.test.yo`, where Z3 now judges the kernel's answer
>   to each obligation too; N4 is `yo test --prove-checks`; N6 is `prove-yir-ops.test.yo`.
> - **N5's second kernel is Lean's own.** `--proofs-to` writes the accepted theorems in Lean's export format and
>   `scripts/lean-slice/check-proofs.sh` gives each to `addDecl` of the pinned Lean, over Lean's compiled core.
>   `nanoda_lib` was tried first: it does not read export format 3.2, which K-D15's Lean writes.
> - **Opt-in until the cost allows it** (coordinator, 2026-12-26). In v0.2.95 a command proves only with `--report`:
>   `yo check ./std` takes 183 s of CPU without it and 1,810 s with it (Linux, a loaded machine). This is a step and not
>   the end state, which stays: contracts are proved and erased at compile time. What has to change first:
>   1. **The time.** The kernel paid for the size of the statement: its steps follow the number of nodes, and a proof
>      mostly names few premises. Since 2026-12-27 a proof is stated with the premises that its certificate names and no
>      other. Over std's 2,889 distinct obligations (Linux, one machine, one run after the other) the proofs take 495 s
>      instead of 885 s: the kernel 63 s instead of 374, the statements 4 s instead of 63, the search 342 instead of 356.
>      No check is lost, and the 9 that had reached the kernel's step limit are proved.
>      What is left is the search, and 268 s of it go to the 959 obligations that end not proved. Each function has a
>      budget of steps, and a check for which none is left counts as not proved.
>      **2026-12-30:** `check ./std --report` takes 1,126 G instructions instead of 2,362 (Linux, the evaluation of std included),
>      with the same budgets and no proof lost (2,514 instead of 2,513). The search now asks a premise again only when a
>      decision above it changed, the simplex works on integers and visits the rows that have the variable, and an
>      obligation is hashed from its bytes and not from a text. A smaller budget saves 4 % of it (a quarter for each check)
>      and loses two proofs, so it stays. A second run over the same files takes 663 G: item 2.
>   2. **What was not proved is not asked again (2026-12-29).** A report keeps each obligation that it could not prove, by
>      the sha256 of the whole obligation and which of the two tries it was, in an entry of the shared cache. The entry's name has the
>      rest that an answer depends on: the compiler (its rules and the width of the target are in it or in the obligation),
>      the slice, the limits of both tries, and the files of the run (`kept_failures` and `failures_name`,
>      `src/verifier/prove.yo`). **A kept failure can only lose a proof, never make one**: a line that says "proved" is not
>      believed, and a hit is charged the work of its answer (§11.7), so a warm run proves the same set. Proofs are
>      searched for and checked again in each run; §11.7 allows to keep their terms as well, which is not built.
>   3. **The memory of a large run.** Two parts of it are gone (2026-12-27). The validator of lowered bodies kept a set for
>      every statement, which made `check ./src` jump past 12 GB before the first proof
>      ([issue](../../issues/fixed/2026-12-26-proving-all-of-src-takes-more-than-12-gb.md)). And each obligation had its own
>      copy of every fact before it, so one function with 900 checks passed 20 GB
>      ([issue](../../issues/fixed/2026-12-27-the-obligations-of-one-large-body-take-gigabytes.md)).

> **Follow-up, not for v0.2.97: the linear forms of `Lia.lean` by the recursor.** With the search cheaper, the kernel is the larger
> part of a proof over std: 60 to 90 ms for each. In 129 proofs it took 2.8 million steps and unfolded 420,000 definitions, more than
> half of them in `Yo.Lia.Lin.*`, whose functions are written with `match` and so go through `casesOn`, `brecOn` and a
> matcher for each constructor. Written with `Lin.rec` directly they need one step for each constructor. The theorems
> about them must be proved again, the slice gets a new version, and every kept verdict is asked again once.

> **What still separates KR from KE** (2026-12-27; brought up to date by each step on the prover). In the order of the work:
>
> 1. **The statements of a check (Y2): written.** A `check` names the first statement that is there for it alone
>    (`CheckFail.from`), rule V13 of the validator asks that they are, and `erase_checks` (`src/yir/erase.yo`) gives a body without
>    given checks and their statements. `tests/internal/yir-erase.test.yo` is net N7 on every kind of check that is lowered.
>    `yo compile` calls the pass (items 5 and 6).
> 2. **Which checks may go: written.** Not every proved one. `prove_checks` (`src/verifier/prove.yo`) answers pairs of a body and a
>    statement beside its rows, without a check that was proved through the body of a callee with a contract (the note under
>    §11.5), and `erasable_checks` (`src/verifier/erasable.yo`) takes from these every `requires` and each check whose own
>    statements can end a run (the next note), unless what could end it is proved as well. `tests/internal/prove-erase.test.yo`
>    asks it on `tests/yir/erase/stops.yo` and `premises.yo` (N8).
> 3. **The callee's contract in place of its body.** Until the generator reads a contracted callee by its `requires` and its
>    `ensures` alone, item 2 leaves out the checks that were proved through one.
> 4. **`old` (Y3).** The copy that `old(...)` takes at the entry stays when the last check that reads it goes. That is a cost and no
>    error, so it can come after the first version. It goes under §11.5's rule 4 only.
> 5. **The printer: written (2026-12-30).** Erasing is a pass over YIR, so it reaches the program only when the C or the LLVM IR is printed
>    from YIR ([`LOWERED_IR`](LOWERED_IR.md) §14: behind a knob in v0.2.96, the default in v0.2.98). The bodies are proved after the
>    evaluation and then go on to the printer, without the checks that may go. Each such body is validated again.
> 6. **The setting: `yo compile` has it.** `yo compile a.yo --proved-checks erase` leaves the checks out, and
>    its line ends with `erased 3 proved checks (set acaea18c), every other check still runs`. `--help` does not name it yet. `yo build` has it too: the three artifact builtins read `proved_checks`
>    (`"keep"` or `"erase"`), `yo build --proved-checks keep|erase` takes the place of what the build file says, and the build prints the
>    same line, in which a check counts as erased when one of its programs left it out. Such a program is not taken from the shared cache
>    and does not start from a copy of the watch. With `--report` a proved check says `erased`, or why it stays. Five programs of `tests/cli-cases` print the same with 250 to 360 checks of std erased as
>    with every check. Still to write: the field in `std/build.yo`'s configs, which comes with the manual when the setting is public
>    ([`SEED_VERSION_AUTOMATION`](SEED_VERSION_AUTOMATION.md)); and `assert`, a call of a std function and no `check` statement, whose
>    proved ones all stay so far.
>    **It is refused with a message of its own until it is opened**; `YO_ERASE_PROVED_CHECKS=1` is for the
>    tests and for the runs of the gate (the CLI case `compile-refuses-to-erase-proved-checks`).
> 7. **The evidence.** One complete run on one commit in which every proved check still runs and none fails (`proved-checks`, net
>    N4), after the repair of the false "proved" of 2026-12-29 (KE's row above), and the twin fixtures of N8.
> 8. **The compiler itself.** KE's gate builds the compiler with `erase`, so all of `src` has to be proved in a time and a
>    memory that CI has. The memory is there: 9 GB. The first run over all of `src` that came to its end (2026-12-30) took 4 h 32 min of
>    CPU time, for 32,542 checks in 16,692 functions (each instance counted), and proved 12,383. It had half of today's budget for a function, and a few files
>    of `src/doc` were not in it. The search and the kernel take three quarters of the time, writing the obligations a seventh. The
>    lowering of bodies (`src/evaluator/yir-build`) alone takes a fifth: large functions, whose obligations have tens of thousands of nodes.
>
> An `invariant` is one check at the head of its loop since #2790, and its row is `proved` only when each way in is. KE's row
> above does not name it among what is erased. Proposed: it is erased too, under that rule. A result cache is not in the
> way: it makes the second build cheap and changes no verdict.

> **A clause can end a run before its check is reached** (2026-12-27, found while Y2 was written). The obligation of a check assumes
> what the path went through, and the statements of the clause are on that path. `ensures((n + u8(1)) == r)` has an
> addition with an overflow check of its own; `ensures(f(r))` calls `f`, which may panic, fail a check or not return. The
> proof says that the clause is true in the runs that get past these. With the clause gone the other runs go on too, and there
> nothing was proved: a later check that was proved from this one would rest on nothing. So a clause goes only when nothing in
> it can end a run: its inner checks are proved and go with it, and each function that it calls is one that always returns
> (no `requires`, no panic, no loop, no recursion, every check in it proved, no write through a pointer, and the same of what it
> calls). A clause that writes through a pointer itself stays as well, because what it writes is read later.
> `Ranges.holds`
> lists what a range has. §11.4's Y2 says "the calls inside a clause go with it"; that holds under this rule only.

> **What a prover without a solver can say about a wrong contract** (2026-12-29, issue #2910). It shows no values. But that a
> contract contradicts itself, or says nothing, is a proof, and the passes that exist can find it:
>
> - **`contradictory`**: the `requires` clauses of a function together prove `false`. Today `assert(false)` is reported as
>   proved in such a function, and nothing says why.
> - **`trivial`**: an `ensures` is proved with every fact of the body left out, as `nothing to prove` is for a `requires`.
> - Found is certain, not found says nothing. Both are rows of the report from v0.3.1, and errors from K6 on. K6 also needs the
>   third probe of DEFAULT_ON_VERIFICATION S2, `infeasible`: from then on a clause that nothing runs may be a premise.
> - **Values that break a check** (`PROOF_KERNEL.breaking-values`, 2026-12-31). When the search finds no proof, the prover tries a few values and
>   evaluates the obligation at them. That breaks the obligation and not yet the contract, because the generator assumes less than the
>   program does (§11.5). So the values are a hint, and what the report says depends on the row:
>
>   | The row | What is printed | Where |
>   | --- | --- | --- |
>   | names nothing unknown | `can fail for: a = 4294967295, b = 1` | the report |
>   | names something unknown | `what is known allows: a = 4294967295, b = 1` | `--explain` alone: the program may never reach these values |
>   | no values were found | what it says today | |
>
>   The report never says "refuted". A run does that: `yo test --props` tries the values first, and a check that fails is printed as a Yo
>   test. This is K6's counter-example. The hint is in v0.3.1, before `--props`.
>   - *The values:* 0, 1, the ends of the type, the constants of the obligation and their neighbours; then a value that breaks a premise is changed.
>     They follow from the obligation, and the limit is a fixed count of evaluations, no clock (K-D11).
>   - *Nothing trusts it.* It accepts nothing and changes no status. A fault in it can only print a wrong hint.
>   - *Two tests are part of the piece:* Z3 confirms the values over `tests/spec` in CI, and an obligation that is proved never gets values.
>   - *The first step is the names.* A hint has to name the variables as the source does. Whether those names reach the obligation is not
>     checked yet. If they do not, that is repaired first, or the hint does not ship.
>   - *Measured with a sketch in Python* over the 624 different obligations of std that stay open (§11.8), against `bv_decide`: it broke 393 of
>     the 598 that are false as stated (66%), and none of the 22 that are provable nor of the 4 without an answer. Half took 14
>     evaluations or fewer, 95% at most 509. The time inside the compiler is not measured.
> - **Which obligation a row belongs to.** `--format json` gives each row the sha256 of its obligation in `obligation` (several are joined with
>   `+`, `null` where there is none), so a tool can go from a row to what the prover was asked. The text report does not print it.
>
> **An author's way out of a true clause that the search does not prove** (`PROOF_KERNEL.way-out`). From K6 on such a clause can
> fail a build, so these are there before it:
>
> | What | When |
> | --- | --- |
> | A check in the code, `if(!p, { panic("…") })`: a branch is a fact | today |
> | `assert(p)` as a `check` of YIR, so that a proved one can go. The generator reads the call as a check already; the kind `Assert` exists in YIR and nothing builds it | v0.3.1, with KE2 |
> | `assert_by(p, { … })` and `calc` (§9): a design doc in v0.3.2, then the two forms with K5's quantified facts | v0.3.3 |
> | A `lemma` that cites a Lean theorem (§8, question 3) | v0.3.4, with K3 |

> **What a report leaves out, it says** (2026-12-31, issue #3021; `PROOF_KERNEL.report-says-what-it-omits`). "N checks, M proved" is read as a
> share of the program, so what is not among the N has to be visible. A check that was given up on is among them: a body that is not
> followed (`not tried: …`) and a function whose budget is spent have their rows, which count as not proved. Three things have none:
>
> | Without a row | What changes | When |
> | --- | --- | --- |
> | An `assert` in a body that is not followed | it gets its row, like the other checks of that body | v0.2.99 |
> | A function of the package that was not looked at: a generic one that nothing in the run instantiates ([issue](../../issues/2026-12-31-the-report-says-nothing-of-a-generic-function-without-an-instance.md)), or a body that the lowering leaves out | the summary ends with how many there are, by reason, when there are any | v0.3.1, before the line needs no flag |
> | A `panic` that the function's own body reaches | `--explain <fn>` and `--format json` name its place. The text report and the counts stay as they are: a `panic` is no check (§11.5). `unwrap` and `expect` have a row already, their `requires` at the call | v0.3.1 |
>
> There is no line per function that says where a call may stop. What the function itself can fail is what its rows with `runs` say, and what a
> callee can fail stands in the callee's. A clause that promises never to stop is not adopted either; the reasons are in
> [the question on trap-freedom](../../issues/questions/2026-10-14-overflow-trap-freedom-as-a-default-obligation.md), which K6 answers.

**What can be proved, and what cannot, is one page**: [`VERIFICATION_COVERAGE`](../reference/VERIFICATION_COVERAGE.md),
a row per construct with a fixture that shows it, checked by `scripts/check-verification-coverage.py`. Each step
above edits its rows. At KR the part a user needs moves to `docs/en-US/FORMAL_VERIFICATION.md` and `docs/zh-CN/`, not
before: the manual describes what `yo` does today.

### 11.3 The generator (KY)

One forward pass over a body's statements in their order, per path, keeping for each place a VC IR term for its
value and a list of facts. It writes no YIR.

| Statement | Rule |
| --- | --- |
| `assign(place, rvalue)` | the place's value becomes the rvalue's term. `prim` by one table of operators (§11.6, N6); `aggregate`, `discriminant`, `len` and `cast` by structure; `ref` and a write through a reference by the place they name |
| `check(kind, operand, clause)` | emit the obligation *facts imply operand*; then add *operand* to the facts, whether it was proved or not, because a false one ends the process |
| `branch` | each target takes the condition, or its negation, as a fact; values join where paths meet |
| a `loop` region | a turn is walked from the head to every jump back to it, and what it ends with otherwise than it began becomes unknown at the head, field by field (the note "Loops" below). Bounds of its counters are guessed, and one that is proved by induction is a fact at the head. An `invariant` that runs is a `check` at the head, so the row above serves it: an obligation at the entry and after a turn, and a fact from there on, proved or not. One that cannot run is a fact there only if KY proved it at the entry and around the back edge |
| `call` | the result is unknown, and so is everything reachable through a `&mut` argument, every `global-mut`, and every place whose type holds an `UnsafeCell` and that an argument reaches (D18's frame, with the cells). A callee that may write through a raw pointer writes more: the note "Raw pointers" below. Then the callee's running `ensures` are facts: its clause range (§11.4, Y2) is evaluated with the arguments and the result, its `old` snapshots in the state before the call. A small callee with no loop, no write and no check that can fail may be read as a definition instead |
| `dyn`, `closure` and `indirect` calls | as a call with no contract, except a `dyn` member, which has its trait's contract |
| a write through a raw pointer, `asm`, a call of an `extern` function | every place whose address was taken becomes unknown; in the first version the checks after it in that body are `not attempted: raw-write` |
| `suspend` | a call with no contract, whatever it waits for: the note "A body that waits" below |
| `drop`, `storage_dead`, `read` | a drop with glue is a call of that glue; the others change nothing |
| `opaque`, a body with `rejections` | the body is not attempted |

The mode is partial correctness, as before: a fact about a call is a fact about a call that returned.

A size or an alignment that only C knows (`size_of` and `align_of` of a type that a C header lays out, or of one that holds such a type) is a
new unknown at each reading. Of an alignment one thing is a fact: it is at least 1. C makes every alignment a positive power of two
(C11 6.2.8), and the C compiler that lays the type out is the one that computes the number. Of a size nothing is said.

> **Raw pointers: what a write may change, and why each rule is sound** (2026-12-29;
> [the S1](../../issues/fixed/2026-12-29-a-check-is-proved-over-a-callee-that-writes-through-its-own-raw-pointer.md)).
> In safe code the borrow checker enforces that a call writes only what its arguments' types lend it, and that nothing else
> names what a `&mut` names. For code with `unsafe(...)` nothing enforces either, so nothing here assumes them. A raw pointer,
> and so a reference made of one, may name any place whose address was ever available: a place that some reference or address
> was made of, what a reference points at, and memory that a value owns (a `Box`, a counted handle), whose address stays when
> the value moves. It names no local that owns no memory and whose address never left the body (the table below): nobody was given
> that address. A reference that the function is handed names no local of the function: the local was not there yet.
>
> **Who has the address of a local** is read off the lowered body, statement kind by statement kind (`src/verifier/yir/lends.yo`, which the walk of a body and a contract at a call both ask), and there is no arm for
> "the rest": a new kind does not compile until it is decided there. What cannot be told counts as lent.
>
> | What the body does | Whose address leaves |
> | --- | --- |
> | `ref`, `addr_of` | the place's. Of one behind a reference or a raw pointer in a local, not the local's: who gets the address of `p.*` has no way to `p` (`tests/prove-yir/reborrows.yo`) |
> | `drop` with glue | the dropped place's: a destructor is handed a `&mut` that no statement makes. Not when only drops lie between it and the end of the local's storage (`_is_last_drop`): nothing is read there again |
> | a call of a closure or through a `Dyn` | the receiver's |
> | a call of the run time that is handed a frame, a future or a variable list | its operands' |
> | `suspend` | nobody's: the future and the item are values that move out. The locals lie in a frame then, whose fields only the body reads and writes |
> | `asm` | its operands': one may be in memory |
> | `opaque` | its operands' |
> | a copy or a move of a value, a call's arguments, an operator, a conversion | nobody's: the value has a new place |
>
> The address is lent **from the statement that lends it on** (v0.2.99). The statements of a body run in the order of their numbers, and the one way
> back is the jump to the head of a loop (rule V2). So before the first statement that lends a local nobody has its address, and nothing can write it;
> when that statement is in a loop, the first turn may have run it, and the local counts as lent from the head of the outermost loop around it. A
> statement on the other arm of a branch counts too, which only forgets more. Each open frame is at a statement of its own (`Lends.arrive`): the
> frames around a callee stay at their calls. A frame that nobody has said a position for counts as past its end, and so does a call that is
> taken by its contract. `tests/prove-yir/not-yet.yo`. The result of a function is what gains by it: its clauses take a `&` of it at the end, and
> before that it is nobody else's.
>
> A **global** and a **capture record** count as lent from the start: any function can take a global's address, and the record lies where the
> closure was made. For the same reason a parameter may name them, so a write to a `mut` global by its name changes what any reference
> points at, as rule 1 says, and a callee that writes one is a writer in rule 4. (`addr_of` of a `mut` global is the one way to such a
> reference; safe code cannot lend one, E0916.)
>
> A write through an address whose local has ended is a write to dead memory, and no rule here speaks of it: a new turn of a loop or a
> new call has a new local, although C may put it in the same place. Nor does one speak of the caller's old place of a value that
> was moved into a call: the parameter is a place of the callee's.
> [The S1](../../issues/fixed/2026-12-30-a-check-is-proved-over-a-destructor-that-keeps-the-address-of-a-local.md),
> [the globals'](../../issues/fixed/2026-12-30-a-check-is-proved-over-a-global-that-is-written-through-its-address.md),
> `tests/prove-yir/destructors.yo`, `escapes.yo` (81 programs) and `globals.yo`.
>
> 1. **A write through a reference** changes the place it names, and it may change what any other reference points at and what
>    a local owns: these may be one place. All but the first become unknown (`_forget_others`). A write into memory that a
>    local owns is the same, and so is a call that is given such memory by value, because safe code may write it.
> 2. **A write to a local that was lent** may change what a reference that a callee returned points at (`_forget_made`). A
>    reference that the function was handed cannot name the local.
> 3. **A write through a raw pointer** may change all of these and every local whose address left (`forget_raw`).
> 4. **A call that is not followed is a write as in 3, unless it is shown to write only what its arguments lent it**
>    (`_may_write_raw`). It is shown when every body it can enter is at hand and every statement of those bodies is one that the table
>    below lets through. The table lists what is harmless, and all else counts as a write as in 3 (v0.2.99; until then the list was one of
>    writes, and a `&mut` that was copied out of memory was not on it:
>    [the S1](../../issues/fixed/2027-01-01-a-check-is-proved-over-a-callee-that-copies-a-mut-reference-out-of-memory.md)).
>    Which value holds the pointer does not matter: it may lie in a private field, in a `mut` global or in a capture. A `drop` with glue that stands in the
>    walked body is a call too.
> 5. **A `&mut` that a callee returned may have been made of a raw pointer**, so a write through it is a write as in 3.
> 6. **The head of a loop** forgets what 1 to 5 say of any statement in it.
>
> **What a call may do and still write only what it was lent** (rule 4; `_writes_only_lent` in `gen.yo`). Call a place *lent* when it is a part of a
> parameter or of a local that the body made, or lies behind a `&mut` in one: its path has no step through a raw pointer, through a `&` or through memory
> that a value owns, it begins in no global and no capture record, and no step reads a union. A type *lends* when a value of it may hold a `&mut`, a closure or a `Dyn`
> (`reach_of`; a type that is not listed there lends).
>
> | A statement | is let through when |
> | --- | --- |
> | an assignment | the place it writes is lent, and its right side is let through |
> | `ref &mut` | the place is lent |
> | `ref &`, `addr_of`, `len`, `discriminant` | always. A pointer is only an address: a write through one has a raw step, wherever it stands |
> | a value that is copied or moved: on its own, into an aggregate, as an argument, into a conversion | its type does not lend, or it comes out of a lent place, one that a `Box` or a handle in a lent place owns included. A constant always: it was made before the program ran and holds no address of a place in it |
> | an operator | its result does not lend. The one that makes a slice reference of an address and a length does not pass, all-zero bytes do |
> | a conversion | its result does not lend; or its operand does and it is one of the four that turn a pointer to a value into one to a view of the same value (`unsize`, and the three of a `Dyn`) |
> | a call of a function | its arguments are let through and so is every statement of its body, which is asked for in the same way. A function without a body does not pass |
> | an aggregate | it is a value where it stands. A literal of a counted (`ref`) type and a future of a function value are blocks of an allocator, which may be the program's |
> | a call of the run time | it is one of two (`_runtime_is_quiet`; the table "The run time" below) |
> | any statement | it names no `thread_local` and no name of C's, in whatever way, and loads or stores no value of a type that only C knows (`_runs_unseen`; "Names that run code" and "Other threads" below). This comes before all other rows |
> | a call through a function value, a closure or a `Dyn`; `asm`; `suspend`; what the lowering left in the tree | never |
> | `drop` | the type has no destructor to run |
>
> This is the one question that is asked about what a statement may write (v0.2.100). The walk asks it at each statement: one that is not let through forgets every place whose address was ever taken, before what the
> statement itself writes and again after it. A call that is not walked asks it of every statement behind the call. A clause asks it of the statements of its range, which besides write no place but a local of their own. A loop does not ask: what a
> turn writes is what the walk of the turn finds.
> | `storage_dead`, `read`, `check`, a branch, a jump, `return` | always |
>
> *Why.* Follow the run of such a call, with every call that it makes. The claim: each `&mut` in a local of one of its frames was reachable from an argument of
> the first call when it began, or names a local of one of these frames or memory that was allocated since. It holds at the start, and each row keeps it. A `&mut` gets into a local in three ways: it is made by
> `ref &mut`, whose place is lent, so it names a part of a frame or of what an earlier `&mut` names; or it is a part of a value that is read,
> which came from such a place; or an operator, a conversion or the run time made it, which the rows leave out but for a conversion to a view, and that names what its operand named. A callee's parameters get values that were let through, and its
> result is a value of a frame. Now take a write. Its place is lent, so it is a part of a frame, or it lies behind a `&mut`, which the claim speaks of. A place that is neither was not
> written. What the arguments lent is forgotten at the call in any case (`hand_over`), and so is what they own (rule 1).
>
> The claim uses no promise about names, since the table asks the statements and no type, but for `lends`, whose answer rests on the types of the fields.
> No promise about when a borrow ended is used either: the writers of `tests/prove-yir/moved-loans.yo` all write through a `&mut` whose borrow had ended.
>
> **The run time: what each of its functions does in C, and why it passes or not** (rule 4; found by a reader on 2027-01-01). A name in YIR says nothing of the C behind
> it. A statement calls the program in three places that it does not show: an *allocator* (the one given as `alloc : .Some(a)`, or the root module's `global_allocator`), and the
> *destructor* of what a counted cell holds, and the *initializer* of a `thread_local`. They are the program's code and may write any place whose address was ever taken.
>
> | Run-time function | The C, and what it calls | Passes |
> | --- | --- | --- |
> | `cell-new`, `atomic-cell-new` | `__yo_new_<T>`: `__yo_rc_alloc_in`, which calls `alloc` of the given allocator, or `__yo_malloc`, which is `__yo_ga_alloc` and so the root module's `alloc` when there is one. Then it fills the new block | no |
> | `rc-decr`, `rc-decr-atomic` | `__yo_decr_rc`, `__yo_decr_rc_atomic`, for a `Dyn` `__yo_dyn_release`. At the last count: `__yo_dispose_dispatch`, which is the destructor, and `__yo_rc_free`, which calls `free` of the allocator that placed the block. The atomic one is an acquire, too | no |
> | `rc-incr`, `rc-incr-atomic` | adds one to the word of the count behind the address it is given, for a `Dyn` by its table (`__yo_dyn_retain`). It calls nothing, but it is a write through an address, and `unsafe` code may give it any | no |
> | `rc-forget-payload` | sets the word of the type to 0 behind the address it is given | no |
> | `gen-next`, `gen-drop`, `coro-resume`, `future-start` | run or end a body of the program | no |
> | `getrandom`, `arc4random_buf`, `BCryptGenRandom`, `getentropy` | the system fills the buffer whose address it is given | no |
> | `va-start` | writes the list it is given | no |
> | `panic` | prints its message and calls `abort`. It does not return, so no state is after it | yes |
> | `ms-sleep` | `usleep`, on Windows `Sleep`. It calls nothing, but a signal handler may run in it | no |
> | `errno` | reads `errno`, the thread's own | yes |
>
> What other statements do in C was read in the same way (`src/codegen/yir/values.yo`, `casts.yo`, `ops.yo`). Two more allocate: the literal of a counted type (`_counted`), and a future of a function
> value. The conversions of a `Dyn` read its table and call `payload_of`, which the compiler makes and which computes an address. A `drop` calls the destructor and the free (`has_drop_glue`,
> the question by which the drop is printed). The rest are loads, stores and operators.
>
> **Names that run code** (by the same reader). In C a use of a `thread_local` is `(*<name>__tl_get())`, which runs the initializer when this thread uses it first, whatever the use is: a read, a write, a
> `ref`, an `addr_of`, an operand of a check. A name of C's is written into the C as it is, and the preprocessor reads it first: it may be a macro that calls a function (`errno` and `stdout` are such in some C libraries). `_runs_unseen` asks for
> every place that the statement touches (`stmt_accesses`, the one list that the validator and the loans pass read, too), and for a function of C's used as a value. Such a statement may write, for a call that is not walked, a clause, a loop's head and the walk itself; the walk
> forgets before it and, for an assignment, again after it, because C does not say which part of an assignment comes first. Each reading of a name of C's is a value of its own, as of a `mut` global. An `extern` object counts as well, since some header
> of the program may define its name. The run time's own objects (`__yo_…`) are no macros.
>
> *Other threads.* What another thread writes to a place of this program becomes visible here at an acquire. Without one it is a data race, which `unsafe` code promises not to make. So a fact about shared memory must not
> live over an acquire. Each acquire that a body can make is a call without a body at hand (an operation of `<stdatomic.h>`, a lock, a join), a
> `suspend`, `rc-decr-atomic`, or **a plain load of an atomic**: `i32(s.done)` over an `atomic_int` is one in C, with the strongest order, and nothing in YIR says so. The body knows such a type only as
> one that C declares, so each load and store of a value of such a type counts (`_runs_unseen`). None of these passes. A struct that holds an atomic is copied without order, so whoever copies it while another thread writes it races. `rc-incr-atomic` is relaxed and orders nothing. A place whose address was never taken has no other thread.
>
> *Signal handlers.* A handler runs between any two instructions of the thread that it interrupts, and no statement shows it. So this is a promise (below): it writes nothing that the interrupted code keeps, but through an atomic. A
> sleep is off the list all the same, since a handler that ends one is what a program would write.
>
> *A value that is known in parts* is handed to a callee part by part (`hand_over`), and that misses no `&mut`: a value has the form of its parts only when all parts of its type are there (an aggregate with as many operands as the type
> has fields, an enum of a known variant with its payload, the one payload of a `Box`), and a part is again such a value, a reference to a known place, or an unknown value, for which its type
> answers. A scalar alone is a term, and a scalar is a `bool` or an integer.
>
> *An enum without a tag.* C has an enum of two variants, one of them empty and the other with one pointer, as that pointer, and a null one is the empty variant (`can_optimize_as_nullable_pointer`; found by the third reader on 2027-01-01). So
> `Option(*T).Some(p)` is `.None` when `p` is null, which is how a program takes what a C function returns. The variant of such a value is the answer of its pointer (`nullable_variant`, `_variant_by_pointer`): known when that is the address of a place
> which lies behind no raw pointer, or was a reference, and otherwise a symbol of the pointer, the same one in every value that holds it; a store into the payload may change the variant. A payload that is never null keeps its variant:
> a reference, a `Box`, a counted handle (the second promise).
>
> *A struct of C's.* `c_include("h", Name : Type)` puts the name of a C type on a Yo struct or enum, and the header decides the rest (`is_foreign_type`; the third reader, 2027-01-01). A field may be a bit-field, which keeps fewer bits than it is given; two fields
> may be members of a union; one may be `volatile` or an atomic; the name of each may be a macro. The compiler checks that each field takes the values of its Yo type at run time (E0638), and no more. So such a value is never taken apart: what is read of a part
> is a new symbol each time, a store into a part leaves the whole unknown, and naming a part counts as code that is not seen (`_reaches_into_c`, the first row of the table). An enum of C's has no known variant. A value of Yo's own that holds one keeps its other parts.
> Of `size_of` of any type nothing is said, and `align_of` is at least 1.
>
> *A `&T` parameter.* C gets a copy of a small value or the caller's address, as `fn_param_is_ptr_borrow` chooses (VALUES_AND_OWNERSHIP, "Parameters"). The prover takes `r.*` in the callee for the caller's place, which is right for both as
> long as nobody writes the place in between. That is a rule of the language: while a function that was given a `&T` runs, nobody writes that place by another way, except what lies in an `UnsafeCell`, and a value with one in
> its own storage goes by its address. Safe code cannot break it: a `mut` global or a `mut` `thread_local` is not lent to a call (E0916), a local that is lent is not written by another argument or a closure (E0910,
> E0911), and a `RefCell` stops the run. `unsafe(...)` promises it. Without it `ensures(out == r.*.a)` of a callee that writes the place through a raw pointer speaks of the old value, and the caller would read it as the new one
> (the example in MEMORY_SAFETY.md). The prover models neither choice, since a program that can tell them apart has no one meaning.
>
> So a proof trusts `unsafe(...)` for one thing about which names are one place, that rule, and for nothing about two `&mut` or about when a borrow ended. `tests/prove-yir/aliases.yo`, `moved-loans.yo` and
> `two-names.yo` hold programs against each rule, `program-code.yo`, `own-heap.yo`, `names-that-run.yo` and `c-names.yo` such whose writes no statement shows; they fail at run time, and none of their marked checks may be proved. On std these rules cost 105 of
> develop's 2,617 proved checks, and one more is proved: 2,513 of the 4,462 for which a proof is looked for. A contract that runs at the call wins part of them back (§11.4, Y2).

**Loops: why each rule is sound** (v0.2.97). At the head of a loop the state has to describe the run before *every* turn.

1. *What a loop leaves alone.* The generator walks one turn from a state H that keeps some of what is known where the loop is
   entered and has a new symbol for the rest. If each way back to the head ends with every kept value unchanged, H describes the
   run before every turn, by induction on the turns: it says less than the state at the entry; and when it describes the run before a
   turn, the walk describes it after that turn, so the kept values are still what the run has, and the new symbols are given the values
   the run has there now. A kept value was made before the loop, so it names no new symbol, and the facts from before the loop
   stay true. Where a value does change it gets a new symbol and the turn is walked again, until nothing more changes. So a write that reaches a
   place in the third turn only is found. The rule believes nothing about statements that the walk of straight code does not believe already:
   aliasing, cells, raw pointers and callees are handled where they are met. `break`, `return` and `try` leave the loop with what they wrote; they
   are no way back, and `continue` is one. After 6 rounds, or 20,000 statements in the turns of one body, or when a turn holds a statement that the walk
   cannot read, only the locals are kept that no statement of the loop stores in and whose address nobody has. (Until v0.2.100 a second list said from the types of the loop's statements what no turn can write.
   It was one more answer to the question of rule 4, and on std it won nothing.) `through` gets every contracted callee of the turn, on every way.
2. *Bounds of a counter.* A claim `a <= b` over integers that a turn changes and terms that no turn changes is **guessed** from the terms
   of the turn (`src/verifier/yir/guess.yo`; only `claim_term` in that file is trusted, which writes the claim and decides one between literals). It is a fact at the head only if
   the kernel accepts a proof that it holds at the entry and, for each way back, that it holds again. The proof of a way back may
   use what holds before that turn, the claim itself included, and other guesses. `held_guesses` begins with all guesses of the body
   and takes out each one that is not proved from those that are left, until none is. Those left are all true: take the earliest moment of a run at which
   one is false at its head; its question for the way the run came there was proved from facts of the path and from guesses about
   earlier moments, which are true. Trusted here, besides this argument: that a term said to stay the same does. The generator
   checks it itself (`_older`): a symbol is as young as the value it is a part of, the referent of a reference as young as the last
   write that may have reached it, and an element at an index that is no literal as young as its first reading.
   A wrap makes no claim true: a step that wraps by name has no fact that it fits, and then the way back is not proved.

**Contracts: what a call of a body that is not walked says, and why** (v0.2.97; `src/verifier/yir/contract.yo`,
`_open_contract` and `_close_contract` in `gen.yo`). A callee whose body is not walked (too long, recursive, with a raw pointer) has
checks for its `requires` and its running `ensures`, and a call that returned has passed them. Nothing here is taken from a clause that
has no check, and nothing from what the rest of the callee's body does.

1. *At the entry.* The first statements of the callee, up to the last `requires` and the last `old` snapshot that a clause reads, are walked with
   the arguments on the caller's state. Control must run through them once and in order, and they must write nothing but the callee's own locals
   (`_only_reads`). So the caller's places are after them what they were before. Each `requires` is asked of the caller, and is a fact from there on.
2. *The call* then forgets what it forgets for any callee that is not walked: what the arguments lend, and all that the note "Raw
   pointers" says when the callee may write through one.
3. *At the return.* An `ensures` is used only if a check of it stands before **every** `return`, with nothing after it but the ends of storage, drops,
   the store of the result, and other such checks; a path that enters below the check does not count. Its range, the statements that are there for
   the check alone (rule V13), has to only read. So the state after step 2 describes the moment of the check, and the range is walked there
   with the arguments, the snapshots and a new symbol for the result. Its operand is a fact.
4. *Which local is what.* A range reads locals of the callee. A parameter has the argument's value if the body never assigns it and never lends it, as `&` or as `&mut`, nor
   takes its address; a snapshot has its value if the entry gave it that and nothing else does. The local that is stored as
   the result has the result. Any other is a new symbol: the clause is true of *some* value there, which is what the run had.
5. *One range for all returns.* The builder makes a range anew for each return. `_same_range` compares them statement by statement, up to the names of
   temporaries and of the local that holds the result, and a clause whose ranges differ is not used. Without that, a range made for
   `return(n)` could say `n` where the clause says the result.
6. *Drops after the check* run code of the program. When the callee drops a value with glue there, the facts stay facts about the moment
   before, and what a raw write may change is forgotten once more; a result that owns memory is then unknown.

`tests/prove-yir/contracts.yo` has a program against each. A small callee's body says more than its contract, so it is walked, and a proof
through it names it (`through`). One kind of callee is taken by its contract although it could be walked (v0.2.99): one that may write through a
raw pointer, has an `ensures` that a call can use, and has more than 40 statements (`_MAX_WRITER`). A walk of it forgets all that a raw write may
change, as the contract does, and most of what it then says of the result is lost with it; the clauses are cheaper and say what was meant.
A call inside an impl of a member that this impl writes later, or leaves to the trait's default, names no function in YIR but `<type id>.<name>`.
The finished type's table of members has it (`_function_of`). It is taken when it alone has the name and the parameter types of the call;
where a body of the name is missing to tell, or two fit, the callee stays unknown.

**Views.** (v0.2.99) A reference or a raw pointer to a slice or a `str` has two words, the address and the number of elements, and the number is a part of the
pointer's value: a copy of the pointer has it, and no write to memory changes it. So the length is known, though the elements are not, of
a `&` that is made of all that a raw pointer points at (`&p.*`, `_raw_len`); of a pointer made of an address and a count (`__yo_slice_from_raw_parts`,
the operator `FatFromParts`); and of the address of a static object that the compiler wrote, a string's bytes or an array (`_address`). What such an object *holds* is not
said: a program may write it through a raw pointer. A value that a `::` constant has is read off its row (`_known`). A callee that makes raw
pointers and has no contract is walked if it only reads (`_only_reads`): to hand out a pointer changes no place, whoever gets it, and each
write through it is forgotten where it stands. `as_bytes` and `len` of a `str` are such. `tests/prove-yir/views.yo`.

**A body that waits.** (v0.2.99) The body of an `io.async`, a `gen` or a `coro` is walked like any other. At a `suspend` it hands over the `io` and the future, or
the item, as a call hands over its arguments; then any code may run, so all is forgotten that a write through a raw pointer may change (rule 3
above): what every reference points at, every `mut` global and capture, what the locals own, and each local that was lent. A local that owns
no memory and that nobody has the address of keeps its value: it is a field of the frame, and whoever holds the frame can go on with the body or drop
it, and nothing else. What the `suspend` gives, the future's result or the argument of the next resume, is a new symbol. Nothing is
assumed of it, and a clause of the async function that was awaited is not used. At the head of a loop a `suspend` in the loop counts as such a write.
`tests/prove-yir/waits.yo`.

**What a question leaves out.** (v0.2.97) A question does not have all the facts of its path.
`src/verifier/yir/needed.yo` keeps those that bear on the goal: the facts that speak of what the goal speaks of, through
any chain of facts, and what the names in them stand for. The name of a path (`g1`) makes no such chain, or everything
in one function would hang together; but when a kept fact depends on a path, a test that tells which path the run took
is kept as well, with what it speaks of. This file is not trusted: a goal that follows from some of the facts follows from
all, so a fact that is left out can lose a proof and never makes one. What it does lose: a check on a path that
cannot be reached for reasons that neither share a name with the goal nor tell between paths that a kept fact depends on.
A goal without names keeps every fact.

**What stays source.** A clause that cannot run (a quantifier, `==>`, a `logic` call, a ghost collection), a
`lemma`, a `law`, a `decreases` and ghost code have no statement, and KY does not read them at KR or KE. They are
translated to VC IR by the part of `vc.yo` that translates clause expressions, carved out as
`src/verifier/spec-terms.yo` when the body walk is deleted. From then they serve as premises, when proved, and as
the goals that K6's rule needs. Leaving a premise out loses proofs and never soundness.

**Generic bodies.** YIR is per instance, so each instance's checks are proved on their own, and the cache makes
two instances with equal obligations one proof. A proof of the abstract body erases nothing (SAFE_MODE_5B §5.1
rule 5 stands) and waits for YIR to keep open bodies; S7 needs it, KR and KE do not.

**`vc.yo`.** From 2026-12-24 the body walk takes fixes only. VERIFIED_FOR_LOOPS VF-1 to VF-4 and
SELF_VERIFICATION's levers stop as work on the walk: a `for` is a `loop` region in YIR already. The walk, with its
24 test files, is the reference KY is compared with, and is deleted when KY, judged by Z3, gives the recorded
outcome for every fixture function the walk judges.

### 11.4 What YIR gains, while its lanes are open

Asked of the campaign's `lowered` lane and the interface's author. None is needed for v0.2.95's cut; Y1, Y4, Y5
and Y6 are wanted by about 2027-01-02 for KY, Y2 and Y3 by v0.2.98 for KE.

| # | Addition | Why |
| --- | --- | --- |
| Y1 | A `check` carries a stable id: the function's definition id and instance, the kind, and the clause's index in the signature; a guard carries its node's token and its kind. Today it has the node id of one process | the cache key, the report, the proved set's hash and the oracle of N7 must mean the same in two processes |
| Y2 | **A clause range.** The statements that compute one check's operand are consecutive and the `check` names the first. A validator rule: the range assigns only temporaries that nothing outside it reads, takes no `&mut` of an outside place, drops only its own temporaries, and holds no `suspend` | erasure is then a deletion the validator can re-check, the calls inside a clause go with it (under the rule of the note in §11.2), and a callee's clause can be evaluated at a call site |
| Y3 | An `old` snapshot is a local of kind `old` (§5.2 of LOWERED_IR has the kind; today only the name `__yo_contract_old_N` marks it), its statements are a range with the reason `old-value`, and it lists the checks that read it | the copy `old` keeps is removed when every check that reads it is |
| Y4 | The body names its function (definition id and instance), and its signature has a table of the written clauses: id, kind, whether it runs (the classifier `_contract_clause_runs`), whether the function is `assumed()`, and the statements of its checks | the callee's contract at a call site; the status `cannot run` in the report; the rule of §11.5 for a trusted clause |
| Y5 | A `loop` region carries its loop's node and the ids of its `invariant` and `decreases` clauses | the loop rule finds the invariant that cannot run, which has no statement (the row says which: `runs`) |
| Y6 | A content hash of a body that leaves out the ids of one process | the cache; N4's equality between machines |

Later, and not asked now: the kind `Assert` built for a user's `assert(...)`, which is an ordinary call today;
open bodies kept; the frames pass keeping each `check` with its id.

### 11.5 What is erased, and what never is

**The rule.** A `check` is erased when the kernel accepted a term for its obligation and every fact that
obligation used is enforced. A fact is enforced when it is one of these:

- a branch condition on the path;
- an earlier `check` on the path, kept or erased by this rule;
- a running `ensures` of a callee, whose check the callee's printed body carries or has erased by this rule;
- the function's own running `requires` (its check is at the entry, or was proved by the call site that chose the
  unchecked entry);
- an `invariant` that cannot run and was proved at the entry and around the back edge in this build. (One that
  runs is an earlier `check` on the path.)

Not enforced, so never a premise of an erasure:
a clause that cannot run and is not proved; the `ensures` of an `assumed()` function where no check runs it; a
`refine` predicate; anything said of an `extern` function.

> **A proof that rests on something not enforced names it** (2026-12-31, issue #3021; `PROOF_KERNEL.rests-on`; it read "the report may
> show"). Today no row does: the generator takes no premise from this list, which
> `tests/prove-yir/shared.yo` holds it to. That a clause is `assumed()` says that its body is not looked at. A clause of such a function that can
> run is a check like any other, and a caller may use it because a call that returned has passed it. So a proof over std's lists rests on std's
> *checks* and not on a belief in its contracts. From the step on that lets a premise in that nothing enforces (K4, for the clauses that cannot
> run), the row says `rests_on` with the clause, through every callee that the proof went through, the summary counts such rows, and no build
> erases a check on one.
>
> What every proof rests on is the same for all, so it is no part of a row: the kernel and the generator, the three axioms of Lean, the theorems of
> the slice (K-D15), and five promises of the `unsafe(...)` code in the program, one of them about aliasing: it writes only memory that is alive, inside the
> value or the block that the pointer was made for; what it makes is a value of its type; it takes part in no data race; a signal handler writes nothing that the interrupted code keeps, but through an atomic; and nobody writes a place while a function runs that was given a `&` to it, except what lies in an `UnsafeCell`. `FORMAL_VERIFICATION.md` ("What is proved") says them to a user. Which functions hold `unsafe(...)`,
> `extern` or `assumed()` is what `yo audit` lists ([`SERIES_0_3`](SERIES_0_3.md) §2).

SAFE_MODE_5B §5.1's rule 2 (a function is all or nothing) is replaced by this rule, and rules 1, 3, 4 and 5 stand.
Why the rule is sound is an induction on a run (VERDICTS-136, Q3).

| Where | KE | Why |
| --- | --- | --- |
| `ensures`, at each exit | erased when proved | |
| `assert`, and the guards for bounds, overflow, division and shift | erased when proved | they are `check` statements like the others |
| `requires`, at the entry | kept; KE2 lets a direct call skip it | it is what makes the body's own premise true for every caller |
| `invariant` | erased when proved at the entry and around the back edge, which is one `check` statement, at the loop's head. One that cannot run has nothing to erase; proved, it is a premise | the check stands where both edges into the head meet, so its proof is the loop rule's two obligations |
| An `unwrap`, an `expect` | their check is a `requires` in std (`requires(self.is_some())`), so: kept at the entry, skipped by a proved call at KE2 | *corrected 2026-12-24: this row called them control flow* |
| An index into a slice, an `ArrayList`, a `Deque` or a `String` | as a `requires`, from K-D14: `Index` and `IndexMut` state `requires(self.has_index(&idx))` and each container defines the observer. Until std's bodies change it is an `if` and a panic, and no step sees it | the ruling in `issues/fixed/2026-12-24-a-list-index-check-is-a-panic-and-no-step-proves-it.md` |
| A `panic`, and an index by key into a map | not a check: control flow that ends the process. The report may later name one that its own body's facts prove unreachable; no precondition is inferred from it | a caller's proof never reads a contracted callee's body |
| Across modules and packages | the rule is the same, but a build proves the checks of its own package only (DEFAULT_ON_VERIFICATION D10). So what KE and S6b erase is the package's, and std's checks stay in a user's program until [the question of who proves them](../../issues/questions/2026-12-29-who-proves-the-checks-of-std-in-a-users-program.md) is answered | every body the program runs is lowered and printed in this build, so nothing else stands in the way |
| A generic function | per instance | YIR is per instance |
| A `dyn` call | the trait member's contract is the premise; the impl's body carries the check | |
| A closure | its body's guards are proved with its captures unknown; it has no contract of its own | |
| An exported function of a library, a C caller | the checked entry, always. An erased `ensures` inside is sound for them: the `requires` was checked | |
| A target of another width | proved per target | `usize` is 32 bits on wasm32 |
| A `yo test` build | nothing is erased, whatever the setting | §11.6, N4 |

> **What may go with a check** (2026-12-29, issue #2910; `PROOF_KERNEL.K-D10`). The rule above says which checks are proved on enforced
> facts. Erasing also takes the check's own statements, so a run must not be able to tell that they are gone:
>
> 1. **Nothing in them can end a run** (the note in §11.2), in them or in a function that they call.
> 2. **Nothing in them changes what is there after the check**: no write through a pointer or to a `mut` global, no drop with glue, no
>    C function, no `asm`, no call through a function value. Nor do they do in C what YIR does not show: name a
>    `thread_local` (its first use runs the initializer) or a name of a C header (it may be a macro), load or store a value of a type
>    that only C knows (an atomic's load is an acquire) or reach into a struct that a header defines. The same holds for a function that they call.
> 3. **A check among them goes on its own verdict.** Where it stays, the outer check stays, whole.
> 4. **The copy of an `old(...)`** goes when no check reads it any more and both its own statements and its drop pass 1 and 2. A
>    clone that allocates does not pass.
>
> It is read off the lowered body and not off the way the clause is written. A clause may call any function; one that breaks the
> rule is proved and stays, and the report says why, as it does for a `requires`. The form that E0637 asks of an observer
> would not do: it allows an operation with a guard, which can end a run, and refuses an assignment to a local, which harms nothing.
>
> *As built (2026-12-29, `src/verifier/erasable.yo`):* 1, 2 and 3 hold; what a closure captured counts as a global in 2, because
> its next call finds it again. Each kind of statement is listed once, in `leaves_no_trace` (`src/yir/erase.yo`); what one does unseen
> is the question `runs_unseen` (`src/yir/unseen.yo`), which the generator asks as well (2027-01-01,
> `issues/fixed/2027-01-01-erasing-a-proved-check-takes-code-with-it-that-a-name-in-it-runs.md`). 4 is not built: every copy stays. The report of
> a build that erases says why a proved check stays (`leave_out`, `src/verifier/prove.yo`).

> **Note, 2026-12-25 (KY; ruled by the coordinator).** The generator walks the body of any small callee it knows,
> with a contract or without one, because the form cannot yet tell a callee's `ensures` from the rest of its body
> (Y2). That is sound, since what it reads is what runs, and it is not modular: a caller's proof can break when a
> contracted callee's body changes and its contract does not. So until Y2 lands each query names the contracted
> callees whose bodies it was read through (`CheckAnswer.Query.through`), counts are given with and without those
> verdicts, and **no build erases a check on such a verdict**. From Y2 on a contracted callee gives its `requires`
> and its `ensures` and nothing else, as the tables above say.
>
> A model of a query refutes nothing while the query leaves out something of the run, so each query also names what
> it leaves out (`lost`), and the generator's answer is then "open" and not "refuted". Three facts
> have no statement in the form: the promise of a refined parameter, a `requires` that does not run, and the fact of a
> cited lemma. Each is a row of Y4's clause table with `runs == false`, and a query names each such row of its function
> and of every callee it was read through; a body whose table is incomplete (`Signature.clauses_recorded` is false)
> says so instead. "Refuted" then says that some values of the parameters' types fail the check, and **not
> that the program can fail**: an invariant that a module keeps of its private fields is written in no clause, so no
> row can name it. `std/crypto/sha256.yo` writes `h._buf(h._buflen)`, and its bounds check is refuted because nothing
> says that `_buflen` stays below 64. KR therefore reports such a check as one that runs, with the values as a hint of
> the `requires` that is missing, and never as a bug.

### 11.6 The nets against a wrong "proved"

| # | Net | Catches a fault in | From |
| --- | --- | --- | --- |
| N1 | Every "proved" has a term the kernel accepted for exactly that proposition; a pass is never believed | a pass | KS |
| N2 | Z3 judges KY's obligations on the fixtures: no negative fixture is fully proved. This does not depend on how strong the search is | the generator | KY |
| N3 | Every obligation the kernel path proves is `unsat` for Z3 through `encode.yo`: two translations of one VC IR term | the Lean encoder, the kernel | KS |
| N4 | **A proved check is kept in every `yo test` build, for good.** A CI job proves the functions of the test suite and of std's own tests too, and a proved check that fails prints `a proved check failed` and fails the battery. `scripts/proved-checks-fuzz.py` does the same with generated programs: random bodies, random claims, inputs at the ends of the types; 100 of them a night (`proved-checks.yml`). From v0.3.1 the inputs of `yo test --props` run through the same checks | the generator, the encoder, the kernel, the lowering | KR |
| N5 | The terms of std's and the fixtures' proved obligations are exported and checked by a second checker of Lean's format, nightly. It is Lean's own kernel. With K3 comes a third that is no port of Lean's, chosen from the arena by its licence and its verdicts there. It has to read export format 3.2: several entries that call themselves independent do (their descriptions, 2026-12-31), `nanoda_lib` does not (its source), and `lean4lean` is derived from Lean's kernel | the kernel | KR |
| N6 | The table that gives each `prim` operator its VC IR term is compared with the C the emitter prints for it, on the edge values of every integer type, by a generated program | the generator's arithmetic | KY |
| N7 | The dump of a body with `erase` differs from the one with `keep` only by the statements of checks in the erased set and the storage ends of locals that only those used; every check that is gone, an inner one too, is in that set (SAFE_MODE_5B §5.3's oracle, on YIR) | the erasure pass | KE |
| N8 | Twin fixtures for each premise that is not enforced and for each thing that a clause may not take with it (§11.5): the check stays. The example projects and the compiler are built with `erase` and pass their tests | the erasure rule | KE |

Nothing here checks that a clause says what was meant. That stays with VERDICTS-128's steps.

**Not covered by N4's generated programs:** memory that threads share. None of them has an atomic, a `Mutex` or a second thread. What stands in for
them is `tests/prove-yir/shared.yo`, six programs whose marked checks fail in a run and are not proved.

**When Z3 leaves at K6** (K-D12), N2 and N3 end, and the two faults they look for need a judge that is not our own search:

- *The kernel and the encoder* have one: Lean's own kernel is given the same theorems every night (N5). K3 adds a
  larger corpus and is not a condition. But N5 has to run: the nights of 2026-12-28 and 29 ended red before Lean saw a
  proof, over fixtures that `yo check` refuses. 2026-12-30 was the first green one, which KE waited for. **K6 needs one on its own commit** (`AGENTS.no-soak-time`).
- *The generator* has none that reads its rules. So Z3 leaves on two conditions. Every rule of the generator has, in
  `tests/prove-yir`, programs whose marked checks fail in a run, and Z3 has judged that none of these is provable. And from
  then on a new rule comes with such programs, which Yo's own search, at parity by then, must not prove, and with
  `yo test --props` (N4) over them. The constructs that come after K6 (closures, `Dyn`, floats, bodies that suspend) are under this rule.
- *Why programs and not a solver.* Z3 decides an obligation; it cannot know that the obligation says too little. The false rule
  about raw pointers (2026-12-29) was found by programs that fail in a run, while Z3 was in CI.
- *What this gives up:* a wrong rule whose bad consequence our search is too weak to find stays unseen until a run
  meets it. If one false proof after K6 is of that kind, a nightly run of Z3 at the tag `z3-final` comes back.

### 11.7 Cost and determinism

- **Limits are steps.** Each pass counts its own steps (eliminations, case splits, instances) and the kernel has
  its limits already (§5, K2). The counts are constants of a compiler version, with no flag in the first releases.
  A limit reached is `not proved: limit <pass>`.
- **No clock.** No timeout decides a verdict in any mode, so a slow machine proves what a fast one does.
- **The cache.** Key: the hash of the obligation's canonical text, the prover's version with its limits, and the target. Value: the
  verdict, **the work it cost**, and the term of a proof. A cached proof is checked again by the kernel; a cached "not
  proved" is an answer, because a wrong one hides a proof and makes none. It lives with the build cache and `yo cache clean`
  empties it.
- **A hit costs what the search cost.** The checks of a function share a budget of steps (`FUNCTION_WORK`), so a hit that was
  free would leave more for the checks after it, and a warm build would prove, and erase, what a cold one does not. A hit
  is therefore charged the work of its verdict, and one that ran out on the first try is tried again exactly when a cold
  run would. The table of one process does this today (`_Verdict.work`, `src/verifier/prove.yo`); a stored one keeps to it.
  The check: the proved set has one hash with an empty cache, a full one and one with half its entries deleted.
- **The slice of Lean core** (§8, question 6; lane KL, 2026-12-25). Opening the full export took 12.3 s, 9.7 s of it for the
  proofs of 2,240 theorems, and no small group of them takes most of it. A proof term meets none of those proofs. So std ships
  `spec/lean-slice.ndjson`: the 347 definitions and 54 inductive types that a term computes with, and 32 theorems as
  statements. It opens in 0.1 to 0.2 s, and all 2,630 distinct obligations of std got the same verdict on it, in the same steps.
- **What is trusted (K-D15).** The kernel and the generator of obligations with its encoder, as before, and now also that a statement in the
  slice is the statement of a theorem whose proof the kernel checked. Three things carry that. CI's `verify` job, leg `lean`, has the
  commit's own kernel check the full export with Lean's three axioms, and compares every constant of the slice with
  it (kind, universe parameters, type, value, reducibility, constructors, recursor and its rules). The compiler
  holds the sha256 of the slice that was compared and hashes the bytes it reads, and `Session.open` refuses an
  axiom that is not on the list of 32. A release needs that leg green on its commit. The generator
  (`scripts/lean-slice/reduce.py`), Lean and the exporter are not trusted.
- **Without the right file nothing is proved, and nothing fails.** When the slice is missing, of another version or edited, `Prover.shipped`
  answers the reason. Every check stays in the binary, and KR's line prints the reason.
- **What is published at KR**: `check ./std` and `check ./src`, cold and warm, time and memory, against the same
  commands with proving off. *Not measured today.* It is not a gate (D16's ruling). The gate is the equality of
  the proved set between machines and between a cold and a warm run.
- **`yo test` does not prove**, as today, so the edit and test loop does not pay.

### 11.8 The order of the passes

By what the written clauses and the checks look like (VERDICTS-136, "What was measured"). It replaces §3's and
K5's order and is re-ranked by KS's and KY's counts.

**Two measurements come before passes 3 to 5 are built** (2026-12-29, issue #2910), in v0.3.1. Neither waits for K3 and no build depends on
them:

1. *The ceiling* (§5): Lean's own automation over std's open obligations. It says which pass closes the most, and the
   passes are built in that order.
2. *The kernel's speed at evaluating a proof*, on Lean's LRAT checker over a mid-size certificate. Pass 4 rests on it: too
   slow, and §8's question 2 goes to the maintainer before the pass is written and not after.

> **The first one, measured 2026-12-31: of the checks that stay open, 97% do not follow from what the prover is told.** They lack
> facts, not search. Std and the prover are those of `6e28e883f0` (v0.2.99): 4,643 checks, 3,142 proved, 8 with nothing to prove. Of the 1,493 others, 144
> have no obligation (117 are checked at a function's entry, 24 were not tried, 3 have no path). Lean's `bv_decide`, which decides goals over machine
> integers, judged the obligations of the other 1,349, with 20 s for its SAT solver:
>
> | Answer | Checks | |
> | --- | --- | --- |
> | false as stated | 1,307 | 97%. Some values satisfy all that the prover was told and break the check |
> | provable | 37 | 3%, at 20 places |
> | no answer in 20 s | 5 | |
>
> - **"False as stated" is no fault of the program.** A value of which the walk knows nothing may be anything. It says that no better
>   search closes the check.
> - **980 of the 1,307 name what is unknown.** One check can name several: what a loop does 610, memory that was written to 503, a raw pointer 469, a body too long to follow
>   292, the body of a callee that is not at hand 279, a call through a function value 161, a form that is not followed 145, a global 44.
> - **327 name nothing**, at 247 places. If the report names all that it does not know, these can fail for an argument that the contract allows: the `+` of the prelude is one. A
>   `requires` closes such a check, or it stays a check.
> - **A stronger search is worth at most 42 checks of std today**, and pass 4 is one. So it comes after the facts (rows 3a to 3c of the table below). Pass 5 cannot be judged by this
>   count: it hands over quantified facts, and no obligation has one yet. It stays last for its small share, 1.5% of std's `ensures`.
> - **How it was counted.** Per check of the report. The prover also asks about loop invariants that it guessed, and about each obligation first with little work; those
>   questions are left out. The first count had them in and was wrong. `scripts/kernel-trial/ceiling/run.sh` repeats it, and `hand.yo` beside it has ten checks whose answers
>   were written down first; all ten came out so.
> - **The other tactics add nothing.** Over 208 open questions of an earlier std, `bv_omega`, `simp_all` and `grind` closed none. One goal took `simp_all` 55 minutes. As a
>   control, `bv_decide` proved 247 of 248 obligations that Yo's prover had proved.

> **The second one, measured 2026-12-30: fast enough, with a checker of our own.** Every figure is of `scripts/kernel-trial/lrat/run.sh`
> on Linux, Lean 4.38.0-rc1, the kernel of v0.2.98 with its kept tables and straight matches.
>
> - **Lean's own LRAT checker cannot be evaluated by a kernel, whatever its speed.** It keeps the assignment in a `Std.HashMap`,
>   whose index goes through `USize`, and the width of a `USize` is an opaque constant of Lean. A certificate with 72
>   learned clauses is refused by Lean's kernel and by ours. `bv_decide` runs the checker as compiled code and adds an axiom for it. Its
>   bit-blaster uses the same maps (read from its source, not run).
> - **A checker for a kernel is 250 lines of Lean with its proof** (`scripts/kernel-trial/lrat/Rup.lean`; axioms `propext`,
>   `Classical.choice`, `Quot.sound`). A clause is one natural number with a bit for each literal, so a step of unit propagation is
>   a few operations that the kernel computes on big naturals. All clauses are in one tree, and nothing is inserted during the check.
> - **The cost follows the hints**, 0.13 to 0.17 M instructions each, and 0.28 M where a clause has 2,200 bits (`x + y + z`, 32 bits). It is
>   no more for the largest certificate than for a small one. Our kernel needs 6 to 21% less than Lean's, except on that goal, where the two are equal.
>
> | Goal | Clauses given | Clauses learned | Hints | Yo's kernel | Lean's kernel | Yo: CPU, memory |
> | --- | --- | --- | --- | --- | --- | --- |
> | `(x + y) + z = x + (y + z)`, 8 bits | 522 | 806 | 9,038 | 1.6 G | 2.0 G | 2 s, 81 MB |
> | the same, 32 bits | 2,322 | 5,842 | 44,047 | 12.5 G | 12.6 G | 8 s, 343 MB |
> | `x * y = y * x`, 5 bits | 420 | 1,079 | 32,719 | 4.3 G | 5.0 G | 4 s, 180 MB |
> | the same, 6 bits | 645 | 2,837 | 141,991 | 18.7 G | 20.0 G | 15 s, 551 MB |
> | the same, 7 bits | 920 | 10,583 | 458,485 | 67.6 G | not run | 50 s, 1.7 GB |
> | `x * (y + z) = x * y + x * z`, 4 bits | 457 | 2,686 | 96,699 | 12.2 G | 14.2 G | 10 s, 332 MB |
> | the same, 5 bits | 750 | 12,933 | 475,444 | 69.2 G | not run | 56 s, 1.9 GB |
>
>   Instructions are those of the certificate alone; CPU and memory are of the whole command, which first checks the soundness proof (2.2 G), on
>   a loaded machine. Ten certificates with one numeral altered were all refused.
> - **What is trusted: nothing new.** `check` is a definition and `check_sound` a theorem: if `check` gives `true`, no values satisfy the
>   given clauses. The kernel checks the proof of the theorem and evaluates `check` itself. The SAT solver and the code that writes the
>   certificate are not trusted: a wrong certificate evaluates to `false`, and the theorem says nothing then. In the slice that std ships
>   the theorem would be taken as a statement, by K-D15, as the 32 of `Yo/Lia.lean` are: its definitions are checked in every process and its proof in CI.
> - **What it does not measure:** that the given clauses say what the obligation says. That is a second function in Lean with its own proof, over
>   the nodes of `Yo/Lia.lean`. *Estimate:* its evaluation costs less than the hints, because it looks at each given clause once.
> - **What it means for §8's question 2:** the first answer holds. No trusted checker in Yo is needed, and the limit is the SAT solver and the
>   memory for a proof, not the kernel's speed: a product of two unknown values of 7 bits is near the edge, and one of 64 bits is out of reach for any
>   of this.

| # | Pass | What it closes | Share it addresses |
| --- | --- | --- | --- |
| 1 | Evaluate and split: KY's own substitution and simplification, then a case split on booleans and on constructors (`is_ok` is a test of the discriminant) | a clause that is true by what the path returned; the `!r || …` and `r.is_err() || …` forms; a `match` on the result | classes 2 and 3: 22.2% of `src/`'s `ensures`, 7.5% of std's; needed inside every other class |
| 2 | Linear arithmetic over bounded integers (KS's pass). "This operation did not overflow" is already a fact after its `check`, so a wrap is read as a remainder only for the operators that wrap by name | comparisons over places, lengths, casts and `old`; the guards for bounds, overflow and division | class 1: 33.6% of `src/`'s `ensures`, 64.2% of std's, 75.9% of std's `requires`; the guards are 44 of 63 checks in the dump goldens |
| 3 | The call rule's two helpers: a small pure callee read as a definition, and congruence for calls of one function on equal arguments | a clause that calls an observer | class 5: 44.0% of `src/`'s `ensures` |
| 3a | **What a loop does** (KY). Rows 3a to 3c are no passes but facts that the walk hands over; they come before passes 4 and 5 (`PROOF_KERNEL.facts-before-passes`) | a check behind or in a loop | 610 of std's 1,307 open checks that do not follow from what is known |
| 3b | **What memory holds after a write, and what a raw pointer reaches** (KY) | an element, a length or a field read after a call or a write | written memory 503 and raw pointers 469 of them |
| 3c | **Bodies**: one too long to follow, and one of a callee that is not at hand (KY, or an `ensures` that says what is needed) | what a call gives back | 292 and 279 of them |
| 4 | Bit-vectors by SAT with a certificate (§8, question 2) | products, shifts and masks | class 4: 4.0% of the fixtures' `ensures`, none in `src/` or std |
| 5 | Instantiation of quantified facts and the lemma library | quantified clauses, as premises until K6: such a clause has no check to erase | class 6: 1.5% of std's `ensures`, 3.2% of the fixtures' |

> **What the rules for raw pointers cost, and what can win it back** (2026-12-29, §11.3). Of the checks of std that develop
> proved and that now run, most are the `requires` of `index`, and most of those have one shape: a list behind a `&` is
> indexed in a loop, under a bound that was read from its length before the loop, and each turn calls something that
> writes through a raw pointer of its own.
>
> ```yo
> sum_into :: (fn(xs : &ArrayList(u32), out : &mut ArrayList(u32)) -> unit)({
>   n := xs.len();
>   (mut(i) : usize) = usize(0);
>   while(i < n, i = (i + usize(1)), {
>     out.push(xs(i)); // the write of `push` into its buffer makes the length of `xs` unknown
>   });
> });
> ```
>
> `BigNat.add` is one. Two ways back, neither of them a promise about `unsafe` code: a contract of the callee that runs and
> says what stays (step 3 of the lane), and, later, the exclusiveness of `&mut` in safe code. The borrow checker enforces that
> one, but it may be used only where no reference in the body or in its callers was made of a raw pointer.

### 11.9 The lanes

Five, at the same time. Briefs are in the coordinator's lane files; each lane's gate is the row of §11.2 it
feeds.

| Lane | Does | Files | Starts from | Waits for |
| --- | --- | --- | --- | --- |
| **KS** (running) | VC IR to a Lean proposition, the linear pass, the term checked in memory | `src/verifier/lean/` | `origin/develop` | nothing |
| **KY** | The generator, the operator table with its differential (N6), the fixture comparison under Z3 (N2) | `src/verifier/yir/`, `tests/internal/prove-yir*.test.yo` | `origin/v0294/yir-combined`, rebased onto develop when step 1 merges | Y4 and Y5 for the call rule and loops; it starts on straight-line bodies without them |
| **YC** | Y1 to Y6 | `src/yir/body.yo`, `validate.yo`, `dump.yo`, `src/evaluator/yir-build/lowered.yo`, `control.yo` | inside the campaign's `lowered` lane | the interface's author |
| **KL** | The slice of Lean core: the pinned export, the closure of the names the encoder and the passes use, the way it is opened, its size and load time | `scripts/lean-slice/`, `src/kernel/`, the release workflow | KS's first list of names | KS's vertical slice |
| **KD** | The driver in the three commands: the cache, the summary line, `--report`, the determinism job; then the erasure pass and its oracles (N7, N8) | `src/verifier/driver.yo` (a new entry beside the old one), `src/cli.yo`, `src/build-runner.yo`, `src/yir/erase.yo`, `tests/cli-cases/` | develop, when KY has fixture obligations and KS a checked term | both; the erasure pass waits for Y2, Y3 and the emitter of v0.2.98 |

What does not delay v0.2.95 to v0.2.99: KY and KS write no YIR and no lowering record (LOWERED_IR's Z4); YC is
record fields and one validator rule, in the lane that already owns those files; KD touches the commands only to
add a line where the `unchecked` count is printed. When build slots are short the campaign's order stands.

### 11.10 Where the kernel and the search stand, and what comes next (2027-01-01)

Written when the work paused at v0.3.0. Done: the kernel (K0 to K2), the obligations and the report (KS, KY, KR), K3's two corpora on one machine.
KE has its own row in §11.2. What is next, in order. The releases are §11.2's and [`SERIES_0_3`](SERIES_0_3.md)'s.

| # | Next | Where it stands | The first step | Target |
| --- | --- | --- | --- | --- |
| 1 | **Facts for the walk**: loops, then memory after a write and raw pointers, then bodies of callees (§11.8, rows 3a to 3c) | Measured: of 1,349 open checks of std, 1,307 do not follow from what the prover is told. `scripts/kernel-trial/ceiling/run.sh` counts again | the shape of §11.8's `BigNat.add`: a list indexed in a loop that writes elsewhere | from v0.3.1 |
| 2 | **Values that break a check** (§11.2, `PROOF_KERNEL.breaking-values`) | Decided, not built. Part 1, the obligation's hash in the JSON report, is in v0.2.99 | find out whether the source's names of the variables reach the obligation | v0.3.1 |
| 3 | **K3's rest**: a nightly job over core and Mathlib, and the entry in the arena | Mathlib is accepted ([`KERNEL_LEAN_CORE_TRIAL`](KERNEL_LEAN_CORE_TRIAL.md) §5). No job repeats it | a runner: the exporter needs 13.5 GB, the kernel 5.5 GB, the file 6.7 GB of disk, one after the other (done so on 2027-01-01). §10's step 2 asks Mathlib's cache server every night, so read its terms and ask its operators first. The entry in the arena is public and needs the maintainer's word | v0.3.4 |
| 4 | **Pass 4, bit-vectors by SAT** (§11.8) | The checker for a kernel exists with its proof (`scripts/kernel-trial/lrat/Rup.lean`) and is fast enough | the function in Lean that turns an obligation into clauses, with its proof. Row 1 comes before it (`PROOF_KERNEL.facts-before-passes`): today it is worth at most 42 checks of std | v0.3.2 |
| 5 | **A faster kernel** (`KERNEL_LEAN_CORE_TRIAL` §6) | The large gains are in. Left: contracts that are proved and erased (up to 23%), a substitution that waits, threads | erase first, when KE has landed: it needs no change of the kernel | none set |

**What is known to be open in the kernel itself:**

- A long string literal whose bytes a proof asks for can end in the limit on depth, which is "not judged". Nothing checked so far needs it, Mathlib included.
- Nothing proves that the kernel is right. Its evidence is the arena's suite, the altered exports and mistakes planted on purpose. A change to
  `src/kernel` runs the first two again, with 0 wrong, before it lands (`scripts/kernel-arena.py`, `scripts/kernel-mutants.py`). The planted
  mistakes are listed in #3028, #3103 and #3104; they were built in by hand, and no script in the tree repeats them.
