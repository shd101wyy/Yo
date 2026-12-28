# A proof is lost when a statement is added earlier in the function, whatever the statement is

**Severity:** S3 — no wrong verdict: a check that was proved runs again, and nothing says that its proof depended on where a count ended.

**Found:** 2026-12-28, as one proof of std (`std/regex/vm.yo:788:58`, the `requires` of `current(t)` in `exec_at`) went away with the third batch of v0.2.96.

## Reproducer

`yo check std/regex/vm.yo --std-path ./std --report`, and count the proved rows of `exec_at: requires of index`:

| compiler | `std/regex/vm.yo` | proved |
| --- | --- | --- |
| develop cb9e4146fb | as it is | 23 |
| develop cb9e4146fb | with 10 statements `_e0 := seen.len();` before the first loop | 22 |
| develop cb9e4146fb | with 40 of them, or 100 | 23 |
| batch 3 of v0.2.96 (9e45aa1291) | as it is | 22 |
| batch 3 | without the two `fill_with_byte` calls before the first loop | 23 |

The added statements read a length and change nothing.

## Cause

The prover walks the bodies of the functions that a function calls, and stops at 6,000 statements for one function
(`_MAX_FOLLOWED`, `src/verifier/yir/gen.yo`). A call past that is not followed: it may change what it was lent, and what was known of
that is gone. So one statement more in any callee moves the place where the count ends, and the calls that are left out are
others. Which proof is lost, or won, follows from that and from nothing in the program that a reader would look at.

In batch 3 the statement was the `unit` value of a function with an `ensures`, which is bound now (2af64101f8, `ensures` on a `unit`
function): `ArrayList.push` has two statements more, and `exec_at` walks many of them. The lowered bodies of
`std/regex/vm.yo` and of all that it uses are otherwise the same, statement by statement (1,498 bodies compared), so the obligation
is right and no fact is missing from it.

## Fix

A limit that a call has to itself, and not one that all calls of a function share, would make a proof depend on its own calls alone. It
has to be bounded as well by what the function may cost (`FUNCTION_WORK`, `src/verifier/prove.yo`), or a test program of 900 checks
walks millions of statements.
