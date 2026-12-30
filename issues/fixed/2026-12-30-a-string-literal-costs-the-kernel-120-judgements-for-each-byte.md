# A string literal costs the kernel about 120 judgements and 0.25 ms for each of its bytes

**Severity:** S2 — a correct proof that names a long text is not judged, and string literals take about a third of the time of a check of all of Lean's core

**Status:** fixed in v0.2.98. Found 2026-12-30 by the early trial of step K3
([`KERNEL_LEAN_CORE_TRIAL.md`](../../plans/backlog/KERNEL_LEAN_CORE_TRIAL.md)).

`yo kernel check` accepts each of these. The time is linear in the length, and the factor is large (Lean 4.38.0-rc1, the
export of the module `Lean`):

| The declaration | Bytes of its literal | Judgements | CPU |
| --- | --- | --- | --- |
| `Lean.Html.namedCharRefData` | 24,469 | 3,005,275 | 6.43 s |
| `Lean.Server.Overview.protocolOverview` | 9,979 | 1,046,881 | 2.35 s |
| 602 declarations with more than 200 bytes | 312,024 | | 76.7 s |

The whole export has 646,305 bytes of string literals. At the rate of the 1,426 declarations with 100 bytes or more
(256 µs for a byte) they take about 166 s of the 472 s of judging. In `Init` they take about 5% and in `Std` about 6%.
A program's documentation is most of it: Lean stores the doc strings of its own syntax as definitions.

## Cause

`_grant_string` (`src/kernel/check.yo`) shows for each new literal that `String.ofList` of its characters gives its bytes, by
reducing Lean's own UTF-8 encoder at that list. It is what keeps a forged `String.ofList` from giving a literal a
meaning (row `PROOF_KERNEL.K2-no-meaning-from-a-name`), and it must not be dropped.

## It also ended in a limit

The judgements nest as deep as the text is long. The first run over Mathlib (2026-12-31) stopped at `_proof_1` of
`ProofWidgets.Penrose.Diagram`, after 174,526 theorems: "limit: the check recurses too deeply". The proof is `rfl` for `hash s = hash s`, and
`s` is a file of 2.66 million characters. All kernels of this tree up to that day stop there.

## Fix

A string literal means `String.ofList` of its characters. That this term is a `String` depends on the types of `String.ofList`,
`Char.ofNat`, `List.nil` and `List.cons` and on no value, so it is checked once for all literals (`_grant_strings`), as for byte
arrays. What the first field of that term is does depend on what `String.ofList` does. `_grant_string` still shows it for each
literal as before, but only when a reduction asks for the field, which most literals never see. A file with a forged
`String.ofList` is refused at that point and no longer at the literal itself. The argument is in
[`PROOF_KERNEL.md`](../../plans/backlog/PROOF_KERNEL.md), at "Computing on naturals is earned".

The proof above takes 10 judgements now. A literal whose field IS asked for costs what it did, and a very long one can still end in the limit.

The other two kinds of literal have no such cost (one definition with one literal, `yo kernel check`): a byte array of 4 million bytes takes 0.31 s,
most of it reading. A natural of 100,000 digits takes 0.11 s and one of a million 9.6 s, because reading decimal digits is quadratic;
one of 2 million digits is above the limit for numerals and is not judged, after 0.04 s.

Tests: `tests/internal/kernel-native.test.yo`, "the type of a literal takes no longer when the literal is long" and the tests around it.
