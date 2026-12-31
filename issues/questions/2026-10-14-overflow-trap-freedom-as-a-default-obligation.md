# Should trap-freedom be a default verifier obligation? The model wraps where safe code aborts

**Kind:** design question — an open decision, not a defect. Filed 2026-10-14
from the F\* audit's assessment of the verifier
(`plans/backlog/FSTAR_ADOPTION_CANDIDATES.md`; the gap itself is recorded
in `plans/backlog/SAFE_MODE_5B_VERIFIED_GUARD_ELISION.md` §2.1 and §5.2 and
in `plans/backlog/SAFE_MODE.md` §14 R4).

## The question

Two documented facts disagree about what a proof means:

- **Safe code traps.** `+`, `-`, `*`, unary negation, `MIN / -1` and
  out-of-width shifts abort with a diagnostic, never wrap
  (`docs/en-US/MEMORY_SAFETY.md` §Integer Overflow).
- **The verifier wraps.** Integers are exact-width bitvectors; `+ - *`
  map to `bvadd bvsub bvmul` and `/` to `bvsdiv`, so the model continues
  past an overflow with the wrapped value. The overflow obligations
  (`no-overflow`, `div-no-overflow`, `neg-no-overflow`) exist but are
  **elision-only**: a plain `yo verify` never asks them
  (`docs/en-US/FORMAL_VERIFICATION.md` §The verifiable subset: "Proving
  that the overflow trap is *never taken* is not an obligation yet").

The 5b plan proves this is sound (the modeled states are a superset of the
reachable ones, §5.2) and measures the cost in completeness: `add_near_max`
with `requires(a > 2147483000)` and body `a + 1000` verifies `ok` with zero
obligations although every call traps (§2.1). So today a verified function
is verified *modulo traps*: "a proven `ensures` holds whenever the function
returns". That undercuts two stated principles at once — D8, "absence of
runtime errors on unannotated code", since an integer trap is a runtime
error the verifier does not report; and D6, "proofs are about the program
that runs", since the program that runs aborts where the model wraps.

A second, dependent question: with trap-freedom proved, is the bitvector
theory still the right encoding for `+ - * < <=`? Dafny, SPARK and Verus
model arithmetic as unbounded integers with range side conditions and keep
bitvectors for bitwise and explicitly wrapping operations; linear integer
arithmetic is decidable and far cheaper than bit-blasting a 64-bit
multiply. D6 chose bitvectors to match `-fwrapv` C, which is the semantics
of `wrapping_*` and of unsafe code, not of safe arithmetic.

## Recommendation

1. **Make the three overflow obligations default in every verify mode**,
   not `--elision`-only. They exist, they have fixtures, and the report
   already prints them under `--elision`. The cost is honesty: fixtures and
   std contracts that lean on silent wrapping will refute and need the
   range `requires` their arithmetic needs (the docs' own troubleshooting
   advice for an extreme-value counter-example). Under `VerifyOrAssert` an
   overflow obligation that is merely `unproven` keeps its runtime trap;
   one that is `refuted` fails the build as any refutation does, so the
   switch needs the fixture and std sweep first.
2. Keep `wrapping_*` / `saturating_*` / `checked_*` and bitwise operators
   on the bitvector model with no obligation; they are the operations whose
   meaning *is* the wrap.
3. **Measure the integer theory before deciding it.** Re-encode `+ - *`
   and comparisons over the fixtures as unbounded integers with
   `no-overflow` as a range side condition (the obligation is then the
   range check itself), and compare query time, rlimit escalations and
   verdicts against the bitvector encoding on `tests/spec/fixtures/` and
   the SELF_VERIFICATION M1 arithmetic laws. Adopt the hybrid only if the
   measurement shows the gain; D6's principle (the model matches the
   program that runs) is kept either way, because with traps as
   obligations the integer model *is* the safe-code semantics.
4. The same obligations feed CP2f (`plans/backlog/CODEGEN_PERFORMANCE.md`): every
   `no-overflow` the verifier proves by default is a trap codegen may
   elide, which is the 5b plan's point.

## Addendum 2026-12-09: Aeneas and Verus

Evidence from `plans/backlog/AENEAS_VERUS_ADOPTION_CANDIDATES.md` (AV11); no new recommendation.
Both tools make trap-freedom part of every proof. Aeneas reads a function as a `Result` and a
specification says it returns `ok`, so an overflow is a failed proof. Verus "makes sure that it
doesn't overflow" at every arithmetic operation in executable code, models machine integers as SMT
integers with range constraints, and sends bit operations to a separate `by(bit_vector)` query
because the mixed query "often fails or, worse, produces fragile proofs" (SOSP 2024 §3.3). That is
recommendation 3's hybrid, in production.

## Addendum 2026-12-15: Dafny

Evidence from `plans/backlog/DAFNY_ADOPTION_CANDIDATES.md` (DA3); no new recommendation.
Dafny's `int` has no upper bound, so no operation on it overflows. A bounded type is a `newtype`,
and "the newtype operations are defined only if the result satisfies the predicate Q": the manual's
own example is the binary search's midpoint, `(lo + hi) / 2`, "erroneous" for an `int32` `newtype`
and to be written `lo + (hi - lo) / 2`. Yo's ports of the tutorial's examples meet five such places,
among them `Abs` at the minimum and that midpoint.

## Addendum 2026-12-31: a clause that promises never to stop (issue #3021)

The issue asks for an opt-in clause on a function under which each reachable `panic` and each unproved guard of the body is an
obligation, and a call of a function without it a place where the caller may stop. It is the same question, asked by the author
and not by default, and it has the `panic`s in it, which the recommendation above leaves out. ADA_SPARK §3.1 (an unreachable
`panic` as an obligation) goes here too. The clause does not touch D12: it would say nothing of a loop that does not end.

**Recommendation: no clause now. K6 decides it with the rest of this question, and an unreachable `panic` is then an obligation wherever an
overflow is one.**

1. *Almost nothing could carry it.* A failed allocation is a `panic` in `ArrayList.push` and in all that grows, so a function
   that pushes, joins two strings or boxes a value cannot promise it, however well it is proved. A form that leaves
   allocation out says less than its name.
2. *It spreads.* Every callee has to state it, std's first, or each call is an open obligation. That is a second contract on
   std beside the one that S6d asks for.
3. *What it would say of one body can be read today.* Each guard, each `assert` and each `requires` of a call has a row, and
   `unwrap` and `expect` are such a `requires`. A `panic` alone has none. With `assert(false, "why")` in its place it has one, and the row
   is `proved` when the place cannot be reached. `--explain` will name the `panic`s that are left (PROOF_KERNEL §11.2).

What would change it: a user who needs the promise for a function without allocation, an interrupt handler or a parser over a
given buffer, and whose rows do not carry it.
