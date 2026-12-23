# A proof kernel written in Yo

**Status: DECIDED 2026-12-19 (maintainer) — backlog. K0 (Z3 left the product) and K1 (`std/big-nat`, §5 "K1 as
built") are published in v0.2.92; the kernel is planned to be written and validated before v0.3.0 (K2 in v0.2.93,
K3: targets, not gates).**
The maintainer decided, after the audit of Rattle
([`RATTLE_ADOPTION_CANDIDATES.md`](RATTLE_ADOPTION_CANDIDATES.md) §13): "implementing a theorem prover or using
existing theorem prover is a must. And we must get rid of Z3", then "a Lean-compatible checker written in Yo is
the correct direction to go", and, of removing Z3 from the product now with the checks kept at run time, "Let's
do that". That audit had recommended against a prover of Yo's own. Its counts are this plan's cost estimate, and
§7 keeps its objections as the risks.

Touches: DEFAULT_ON_VERIFICATION.D2, DEFAULT_ON_VERIFICATION.D9, DEFAULT_ON_VERIFICATION.D15, DEFAULT_ON_VERIFICATION.D17

Fact base: `origin/develop` `2d76461848`; Rattle at `3237c1496`; the Lean Kernel Arena
(<https://arena.lean-lang.org/>) and `ammkrn/nanoda_lib` as read on 2026-12-19. **M** marks a figure counted for
this document, *Estimate* a figure nobody has measured, *Judgment* an assessment.

## 1. The decisions

| # | Decision (maintainer, 2026-12-19) |
| --- | --- |
| K-D1 | **Proofs are checked by a kernel for Lean 4's type theory, written in Yo.** It reads the declarations Lean exports and checks each one. It is the only trusted prover code |
| K-D2 | **Z3 leaves the product now (K0).** No build fetches or calls a solver, and no command, flag or variable of `yo` names one. Every clause that can run is asserted at run time, in every build. Z3 stays in CI as tests only: the internal verifier tests call it in-process, in one job, over `tests/spec`, `std/spec` and `std/collections`. It leaves CI when K4's encoder replaces `encode.yo`: its last verdicts are recorded and its code is deleted. *Amended 2026-12-21 (maintainer, option B). It read "Z3 stays in CI as the oracle over `tests/spec` until K6, and is then deleted"* |
| K-D3 | **A proof about a Yo program is written in Yo.** `requires`, `ensures`, `invariant`, `decreases`, `logic`, `lemma`, `law` and `ghost(...)` stay. The Lean proposition an obligation becomes and the Lean term that proves it are compiler output, as SMT-LIB is today |
| K-D4 | **Mathlib is checked, not translated.** Yo's kernel checks Lean's own export of Mathlib, so a statement means what it means in Lean. New mathematics is written in Lean and elaborated by Lean, which is not trusted for it, because the kernel checks every term |
| K-D5 | **No tactic language and no dependent types in Yo.** Dependent types are in the kernel's term language, not in Yo's type system ([`DEPENDENT_TYPES_POSITION.md`](../reference/DEPENDENT_TYPES_POSITION.md) stands). The search that finds a proof is a closed set of passes, and §9's test for a tactic stands |
| K-D6 | **A clause means what it does when it runs.** Machine integers keep their exact, wrapping meaning (FORMAL_VERIFICATION D6 stands). The kernel path models them as Lean's bit-vectors, and as integers modulo 2^w where arithmetic decides the goal |
| K-D7 | **`yo verify` is deleted at K0; one prover, in the commands that build, from K6; `yo kernel` checks Lean exports only** (maintainer, 2026-12-21: "If we decide to delete the `yo verify` subcommand in the future, then I suggest we delete it right away, otherwise it could be misleading"). With it go `build.verify`, `--proved-checks` and `proved_checks`, `yo init`'s `spec/` scaffold and every solver flag. Proving a Yo program is the job of `yo check`, `yo compile` and `yo build` (DEFAULT_ON_VERIFICATION D10); from K0 to K6 they prove nothing and say so. The kernel path is built behind an internal harness and `yo check --lean-export` from K4, and enters the three commands once, at K6, under S6a's rule; the per-function report arrives on `yo check` then, and erasure at S6b. `yo kernel check <export>` reads a Lean export and never Yo source |

K-D6 corrects two answers given to the maintainer on 2026-12-19, which said that mathematical integers in a
clause were required before the freeze. They are not. From K0 the run-time assert is what a clause means, and a
proof has to be about that same meaning. The freeze at v0.2.94 owes this plan no surface change.

## 2. What it reverses

| Standing decision | Where | Now |
| --- | --- | --- |
| "A self-hosted prover stays a non-goal" | [`THEOREM_PROVING_DIRECTION.md`](../archive/THEOREM_PROVING_DIRECTION.md) §5 (archived with this decision; §9 has what carries over); `plans/ROADMAP.md`, Non-goals | reversed by K-D1 |
| "Z3 only" | [`FORMAL_VERIFICATION.md`](FORMAL_VERIFICATION.md) D2 | Z3 is out of the product at K0, is CI's oracle as tests only until K4, and is then gone |
| "The solver must run wherever `yo` runs" | DEFAULT_ON_VERIFICATION D9 | superseded by K-D2: no solver runs where `yo` runs |
| "keep Z3" (2026-11-04) | [`BEND_LAWS_AND_AGENT_LOOP_LESSONS.md`](../archive/BEND_LAWS_AND_AGENT_LOOP_LESSONS.md), addendum | reversed |
| Tier 4, "a proof engine inside Yo", is "never" | [`THEOREM_PROVING_NEXT.md`](../archive/THEOREM_PROVING_NEXT.md) (archived with this decision) | reversed |
| "`yo verify` with the pinned Z3 stays the only proof path a Yo author uses" | [`PROVEN_CORE.md`](PROVEN_CORE.md) V4 | the path becomes the kernel's; PROVEN_CORE's "contracts read as Lean propositions over Core" is K4's target |
| Erase by default at v0.4.0; proved by default at about v0.6.0 | DEFAULT_ON_VERIFICATION S6b, D15; [`PROVED_BY_DEFAULT.md`](PROVED_BY_DEFAULT.md) S7 | both wait for K6; D15's rule stands, with the kernel path in the solver's place |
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

**Obligations (K4).** The walk stays: the havoc rule for a loop, the call rule, `old`, the frame of a call. What
it emits changes, from SMT-LIB to a Lean proposition over Lean core's own `BitVec`, `Int`, `List` and `Array`. A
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
made when a release is built, checked by the kernel once and kept in the cache as a checked environment. So
proving a Yo program needs no Lean on the author's machine: the walk, the search and the kernel are all in `yo`.
Lean is needed in three places, none of them a user's build: the release pipeline, which exports that slice; K3's
job, which exports Mathlib (§10); and an author who writes new mathematics in Lean to cite it (§8, question 3).

**Until then.** A clause that can run is asserted at run time. A clause that cannot run (a `forall`, an
`exists`, a `logic` call) is counted `unchecked` in the build's summary, which names the first five by function and
line. The full list is the manual's: a clause
that quantifies, uses `==>` or a std/spec ghost collection (`seq_*`, `seq_of`, `ms_*`, `set_*`, `str_bytes`),
uses `distinct` or calls a `logic` function, and every `lemma`, `law`, `decreases` and `invariant`. Until K4,
CI's tests check the ones in `tests/spec`, `std/spec` and `std/collections` with Z3. Anywhere else, and
everywhere from K4 to K5, such a clause is type-checked and nothing else. So a function is specified only by a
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

**Does the verification design change? Is `invariant` removed?** No. An invariant is owed by the rule for
loops, not by Z3: Rattle, whose proofs a kernel checks, makes its authors write one for every loop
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
| Erasing a proved check | | none until S6b, after K6: every check stays in the binary. `--proved-checks` and `proved_checks` are deleted at K0 and return with S6b |

## 5. Steps

A step is a target, not a gate, as in `plans/ROADMAP.md`.

| Step | What | Gate | Target |
| --- | --- | --- | --- |
| K0 | **Z3 leaves the product, and `yo verify` with it.** `check`, `compile` and `build` neither fetch nor call a solver. Deleted: the `verify` subcommand with its report, `--format json`, `--explain` and `--write-baseline`; `--solver-path`, `--rlimit`, `--require-solver`, `--solver-notice`, and `YO_Z3_PATH` as something `yo` reads; `build.verify`; `--proved-checks` and `proved_checks`; `yo init`'s `spec/` scaffold; the release pipeline's Z3 (`solver.yml`, `scripts/build-static-z3.sh`, `scripts/solver-smoke.sh`) and the installers' mention of it; `scripts/verify-fixtures.py`; the CI jobs `guard-elision`, `verify-src` and `spec-src`, the last being one of the two `check --require-solver` gates. Converted: the fixture sweep and the runs over `std/spec`, `std/collections` and the laws battery become `tests/internal/verifier*.test.yo` tests under `YO_TEST_Z3=1`, in the one job that installs Z3. Kept, reachable from those tests only: `vc.yo`, `terms.yo`, `encode.yo`, `z3.yo` and the verdict code. Every clause that can run is asserted; a clause that cannot is counted `unchecked`. The manual, the pack and `AGENTS.md` say what a contract is: a run-time check, and that no command proves in this release. K0 publishes the assert sites' counts and sizes (§8, question 7) | the CLI goldens; the oracle's tests green in CI; no solver flag and no `verify` subcommand in `yo`; no `z3` in a release bundle | v0.2.92 |
| K1 | Big naturals in std | property tests against a second implementation in CI | v0.2.92 |
| K2 | The kernel passes the arena's suite: every invalid proof refused, every valid one accepted. The suite is a download of 11.9 MB (2026-12-20) and needs no Lean on the box. The export is NDJSON (`lean4export`'s `format_ndjson.md`, 3.1.0): a natural literal is `natVal`, a JSON string, read as decimal (the schema does not state the base), through `BigNat.from_str_radix`; the format "is still in flux" (its issue #3) | the suite, in CI, pinned by the tarball's hash and date: every invalid proof refused by a verdict (a crash or a timeout of Yo's kernel is a failure, not a refusal), every valid one accepted, the corner cases reported outside the gate. A nightly job follows the arena's head | v0.2.93 |
| KS | **The spike: a thin slice of K4 and K5, before K3.** The propositions of the valid fixtures' obligations in the quantifier-free integer and bit-vector fragment, and one pass, linear integer arithmetic with a wrap read as a remainder. It answers whether the search can carry the product before more is spent on the kernel's speed | the counts below, per fragment, published, with each rule written before the run | v0.2.94, ahead of K3 |
| K3 | Lean core, then Mathlib, checked from Lean's export; the kernel entered in the arena. The slice of Lean core that KS's propositions name is checked first, for KS | a nightly job; time and memory published beside the official kernel's on the same pinned export (its version named); the axioms the export uses, from a census, with any beyond `propext`, `Quot.sound` and `Classical.choice` reported as `assumed()` is; the kernel's evaluation speed on Lean's LRAT checker over a mid-size certificate (§8, question 2); mutants of valid exports judged as a second checker judges them | v0.2.94, after KS, beside the freeze; v0.3.1 if it slips |
| K4 | Obligations as Lean propositions; a term written by hand closes the first ones. It starts with a table written before the encoder: each sort of the VC IR (`SeqS`, `FunS`, `ArrS` as `Set` and `Multiset`, byte strings, `Uninterpreted`), the Lean type it becomes and the lemmas the passes will need, one row per ghost collection, and the Lean operations that have C's truncating division and remainder (K-D6). While `encode.yo` can follow the walk, the fixtures' Z3 verdicts test K4's changes to it before and after. **Z3 leaves CI in the change that replaces `encode.yo`:** each fixture function's last outcome is recorded in `tests/spec/z3-final-outcomes.tsv` (with `std/spec`'s and `std/collections`'), the parent commit is tagged `z3-final`, and `src/verifier/z3.yo`, `encode.yo`, the verdict code, the solver-dependent tests and the CI job's Z3 step are deleted. `yo` can write an obligation and its term in Lean's export format (`yo check --lean-export <file>`, which changes no verdict), for a second check by another checker (§4). The kernel path runs behind an internal harness, and no build's result depends on it before K6 (K-D7) | each `tests/spec` fixture has its proposition, `spec-seq`, `spec-set`, `spec-multiset` and `spec-str-bytes` included; the kernel accepts a hand proof of the simplest, and so does a second checker of its export; the record is made and no solver is left in the tree | after K2 |
| K5 | The search passes, in the order of §6's shares: arithmetic and congruence, then bit-vectors, then quantified array facts. From the first `ok`, a function the kernel path calls proved keeps its asserts, so an assert that fires on one in a test is a fault of the walk, the encoder or the kernel | the parity count against `tests/spec/z3-final-outcomes.tsv` only rises: the share of its non-vacuous `ok` rows the kernel path proves, per fragment; no negative fixture is proved; no assert of an `ok` function fires | after K4 |
| K6 | **Parity, and the builds prove.** Every `ok` fixture row of the record is proved by the kernel path, with added proof steps where the search needs them, and every `refuted` one is refused. The same change puts the kernel path in `yo check`, `yo compile` and `yo build` under S6a's rule (a clause nothing runs must be proved again, so `unchecked` ends), and `yo check` takes `--report`, `--format json` and `--explain <fn>` (K-D7). Z3 went at K4; if K4 kept `encode.yo`, it goes here at the latest | the count at 100% for a week | when it holds |
| after K6 | Erase by default (DEFAULT_ON_VERIFICATION S6b), then proved by default (PROVED_BY_DEFAULT S7), on the kernel path | their own gates | not before K6 |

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
Lean, compared exactly: none depends on a value, so the data of every literal has its type. A string literal also
needs `String.ofList` of its characters to give its bytes. With `--axioms`, `propext`, `Classical.choice` and
`Quot.sound` are compared with what they state in Lean, and so are `Eq`, `Iff`, `Nonempty` and `Quot` under them.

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

**Before v0.3.0 (maintainer, 2026-12-19: "Can we plan the checker to be implemented and verified before
v0.3.0").** K1, K2, KS and K3 are placed in the three releases before it. At the tree's pace of a release every
two days or so, that is about two weeks for some 13,000 lines of Yo. *Judgment:* K2 is likely. KS and K3 do not
both fit in v0.2.94, and since KS goes first, K3 is the one that moves to v0.3.1. Three things make K2
reachable: the theory is fixed and documented; `nanoda_lib` and `lean4lean` are complete
checkers to read, both under the Apache License 2.0, so a port carries their notice; and the arena's suite says
yes or no for each of 248 exports without a person judging. Two things can break the schedule: a program of this
size and shape will meet compiler bugs, each of which is filed and fixed first; and Mathlib's size is a test of
memory and speed that the suite is not. None of them gates the freeze or v0.3.0: the kernel adds a command and a
std module and changes nothing that exists, so a slip moves a sentence in the release notes and no date.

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

**The ceiling (after K4's first propositions, before any K5 pass beyond KS's).** Lean's own automation (`simp`
over a lemma set, `omega`, `grind`, `bv_decide`) is run over the obligations as an offline producer of terms,
and the kernel checks what it returns, refusing a term that rests on `sorryAx`. The share it closes, per
fragment, is the most a search in Yo can reach without a new idea, and it covers the quantified share before a
pass for it exists. It is a measurement: it runs where Lean is installed, and no build and no gate depends on it.

**What "verified" means at v0.3.0.** Validated: the arena's suite, Lean core and Mathlib checked with the same
verdicts as Lean's own kernel, and the kernel entered in the arena beside the others. It does not mean proved
sound. A soundness proof of the kernel is a later item of the kind [`PROVEN_CORE.md`](PROVEN_CORE.md) plans for
its Core checker, and `lean4lean`'s formalization of the theory is where it would start. The kernel is also not
proved in that window: after K0 its own contracts are run-time checks, like the rest of `src/`.

**Why Z3 stays in CI until K4, as tests only (maintainer, 2026-12-21; it read "until K6").** On 2026-12-19 the
maintainer kept Z3 in CI until K6. On 2026-12-21 they deleted the command that reached it ("otherwise it could
be misleading") and set its exit at K4. Until then Z3 is called by `tests/internal/verifier*.test.yo`, in-process,
under `YO_TEST_Z3=1`, in one job, over `tests/spec`, `std/spec` and `std/collections`, and by nothing else: no
command, no flag, no script. The whole-tree gates over std and `src/` are dropped: of the 2,135 std functions
the walk enters it proves 86, 81 of them vacuous, and the written-spec rule those gates also carried becomes
S6c's structural check. What Z3 does until K4:

- It tests the walk. The evaluator changes in every release and `vc.yo` reads what it produces; D18 (v0.2.91)
  and VERIFIED_FOR_LOOPS VF-1 (v0.2.93) change `vc.yo` itself. Without a solver nothing says whether a changed
  obligation is right.
- It tests K4's own change to the walk, before and after, for as long as `encode.yo` can follow.
- It checks the text that cannot run, in the three places above, through the v0.3.0 release.

Why not until K6. After K4 a live solver would be a differential for K4's encoder. That is given up: the walk
would have to stay encodable to SMT-LIB while it is reshaped for Lean, and once a prover is in the tree the
fixtures test the chain themselves. From K4 the nets are the record of Z3's last verdicts
(`tests/spec/z3-final-outcomes.tsv`, at the tag `z3-final`), the valid fixtures that must be proved and the
negative ones that must be refused, the asserts every function called proved still carries (none is erased
before S6b), and a second checker of the exported terms. From K4 to K5 nothing judges a new obligation.

K0's order with S6a. S6a lands in v0.2.91 as planned. After it a run with no solver already passes, "with G6's
one line" (DEFAULT_ON_VERIFICATION D17), so no build changes its result at K0. What changes is that no build proves: D17's "must be proved" becomes the `unchecked` count in every build until K6. What K0 stops
is the work that only a solver in every build needed: the G3 overhead work, solver distribution past what exists,
PROVED_BY_DEFAULT's stage A measures of `rlimit_used` and `brittle`, and the lemma-trigger tuning of T1 and T4.

## 6. What the search has to reach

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
- **The asserts cost run time, and erasing them waits for K6.** An `invariant` runs on every turn of its loop,
  and an `old(...)` keeps a copy. No plan records what that costs (A: grepped DEFAULT_ON_VERIFICATION,
  SAFE_MODE_5B_VERIFIED_GUARD_ELISION and PROVED_BY_DEFAULT for a measurement). K0 measures it (§8, question
  7).
- **The walk stays trusted, and from K4 to K5 nothing judges a new obligation.** Every false proof on record
  came from `vc.yo`. Until K4, CI's tests run it against Z3 on every fixture. After K4 no second translation of
  the obligations exists. The nets then need no solver: the record of Z3's last verdicts, the negative fixtures,
  the asserts that every function called proved still carries (S6b's gates G1a and G1b are this net on
  generated inputs), and a second checker of the exported terms.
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
   and neither is trusted. It needs fast evaluation in the kernel, which K3 measures. A trusted checker in Yo is
   the fallback only if that measurement rules the first out, and it is the maintainer's decision, because it
   amends K-D1's "the only trusted prover code"; a goal closed that way has no term, is counted on every result
   as `assumed()` is, and a second checker sees an axiom there (§4).
3. **Can a Yo `lemma` cite an imported Lean theorem?** *Recommendation:* yes, after K4, as a `lemma` with no
   body whose statement the compiler shows to be the theorem's; it is the one place a proof is written in Lean.
4. **Is Lean's export of Mathlib built in CI or fetched?** *Recommendation:* built in a nightly job from a
   pinned Mathlib commit and cached by its hash; nothing in `yo build` depends on it.
5. **Does the search write terms directly, or certificates that a small trusted step turns into terms?**
   *Recommendation:* terms. A second trusted translator is what K-D1 exists to avoid.
6. **How large is the slice of Lean core that `yo` ships, and is it checked on every machine?**
   *Recommendation:* only the declarations the encoder and the passes name, with what they depend on; checked
   once per installed version and cached by its hash, so a wrong slice is refused where it is used and not only
   where it was made.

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
   keeps). *Recommendation:* no setting that drops a kind of check is decided before the freeze. K-D2 stands:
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
- **A second prover for an author to learn.** The kernel path is the one prover; CI's Z3 is an oracle until K4,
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
