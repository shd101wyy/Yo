# A string literal costs the kernel about 120 judgements and 0.25 ms for each of its bytes

**Severity:** S3 — a performance observation: string literals take about a third of the time of a check of all of Lean's core

**Status:** open. Found 2026-12-30 by the early trial of step K3
([`KERNEL_LEAN_CORE_TRIAL.md`](../plans/backlog/KERNEL_LEAN_CORE_TRIAL.md)).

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

## A direction, not worked out

Show it for a character and a tail that is a variable, once for each character in use, and not again for each place where
the character stands. That is sound only if the encoder's result for `c :: cs` is, by conversion, the bytes of `c`
before the result for `cs`. Whether Lean's encoder reduces that way with a free `cs` has not been looked at.
