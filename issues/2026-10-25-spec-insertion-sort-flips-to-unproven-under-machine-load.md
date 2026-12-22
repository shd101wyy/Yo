# `spec_insertion_sort` flips to unproven under machine load

**Severity:** S3 — `yo verify tests/spec/fixtures/valid` reports
`spec_insertion_sort` as `unproven` on a loaded machine and `ok` on a quieter
one: the same source, compiler and Z3 pin give different verdicts.

**Status:** open. **Found:** 2026-10-24 by the `style/while-true` verifier A/B
(develop `82671f612`, tree binary, pinned Z3 5.1.0, a 64 GB box running ~12
concurrent heavy jobs).

## Reproducer

```sh
yo verify ./tests/spec/fixtures/valid/spec_insertion_sort.yo --no-cache
```

Measured runs of the identical query (the SMT goal text compared equal
across the first four):

| Run | Tree | `loop-invariant-iterate~2` |
| --- | ---- | -------------------------- |
| directory run, 2026-10-24 ~18:30 | develop `39c8723fe` | proved |
| directory run, same window, in parallel | `style/while-true` (fixture unchanged) | unproven (`unknown`) |
| directory run, 2026-10-25 ~00:40 | develop `82671f612` | unproven (`unknown`) |
| file alone, 2026-10-25 ~01:00 | develop `82671f612` | unproven (`unknown`), 16 queries in 129 s |
| directory run and file alone, 2026-10-25 ~07:00 | develop `cff2cfa60` and the branch | proved; alone 16 queries in 93 s |

## Analysis

`src/verifier/z3.yo` promises byte-identical verdicts: the budget is the
deterministic `:rlimit`, and the `:timeout` (30 s per query, `encode.yo`) is
only a crash-guard backstop. A verdict that depends on the run suggests the
wall-clock backstop fires before the rlimit is spent when the box is loaded,
and the harness maps that `unknown` to `Unproven` like a budget exhaustion.
Not yet confirmed: the harness does not record Z3's `:reason-unknown`, which
would tell a `timeout` from a `max. resource limit exceeded` / `canceled`.

## Update, 2026-12-23: the wall clock is the cause, and the tests no longer depend on it

`run_vc_query` now tells a wall-clock stop from a spent rlimit, asks again with four times the backstop (120 s) and 20
times the rlimit, and does not cache a wall-clock `unknown`
(`issues/fixed/2026-11-04-the-verify-cache-stores-wall-clock-unknown-verdicts-and-keys-on-the-pinned-z3-version-not-the-binary.md`).
On a loaded machine even the second answer can stop at the clock.

`tests/internal/verifier-insertion-sort.test.yo` loads this fixture with the default backstop. No CI job ran it with a
solver until PROOF_KERNEL K0. Run with `YO_TEST_Z3=1` on 2026-12-23 (9697226e56, load 37 to 39), its first test failed:
`insertion_sort proves, got: [...spec-insertion-sort.yo:21=unproven []]`. The verdict cache of that run holds an answer
for every query of the function but `loop-invariant-iterate~2`, so that one stopped at the clock.

Measured directly the same day with v0.2.91 and a timing wrapper around Z3, over the 252 fixtures the verifier tests load
(2,015 queries, load about 28): the second answer to one query of this fixture stopped after 120 s of wall clock and 117 s
of CPU with `unknown`.

The test now sets `timeout_ms` to 300000, ten times the default, as `verifier-fixtures.test.yo` does. The rlimit, which
decides the verdict, is the same. So do the other files that ask a query of more than 5 s of CPU:

- `verifier-list-len.test.yo`: `dml-append-seq.yo` and `dml-append-seq-false.yo`, 19 s, proved;
- `verifier-ghost.test.yo`: `verifyplus-unproven-lemma-caps.yo`, 81 s, `unknown`, which the test expects;
- `verifier-negative.test.yo`: `transparent-recursive-false.yo`, 38 s, `unknown`.

`verifier-law.test.yo` loads six more fixtures with such queries, but at an rlimit of 3,000 to 20,000 of its own, where they
end early.

## What is left

`default_verify_run_config` keeps the 30 s backstop, so another test with a query this long would flip the same way. The
prover has no user-facing command since PROOF_KERNEL K0, so only CI's tests are affected, and they go with Z3 at K4.
