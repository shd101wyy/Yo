# `--report` and `--prove-checks` take gigabytes for one body with many checks

**Severity:** S2 — a program with one large function (thousands of statements, hundreds of checks) makes `yo check --report` run out of memory; without `--report` nothing changes.

## Seen

`yo test ./tests/string/string.test.yo --prove-checks` compiles its tests in batches of 100. The batch of tests 200 to 299 reached 20.6 GB after
2,237 s and was still growing when it was stopped (v0.2.95 before the cut). CI's runner has 16 GB, so the job "Proved checks" died there.

## Measured (2026-12-27, x86_64 Linux)

- **Which body.** A build that prints a line for each finished function got through all of std and the closures of the tests (1,813 functions) below
  1 GB. Then it was in the last body, the `main` that the test runner writes, until it was stopped at 3 GB. That `main` has all 100 tests in it, one `if`
  after another, about 17,700 lines of dump.
- **Which phase.** No obligation of `main` had been asked by then. So the memory is in `body_obligations` (`src/verifier/yir/gen.yo`), and not in
  the search, the kernel or the validator.
- Tests 200 to 259 in groups of ten: 372 to 472 MB each, and no growth.

## Cause

Two things that grow with the square of the body, one found by measuring what was left after the other:

1. **A query for each check.** Each had its own copy of all facts of its path and of the declarations of the variables they name, and all queries of a
   body were kept until its walk ended. The facts of one test stay in the state after it. Each state had its own copy of the list of facts too.
2. **A symbol for each dead local.** A call that may write what some `&mut` names gave a new symbol to every local that was ever lent, and each place
   where two paths meet one more to every local that differs, with facts that say what it is. In this `main` nearly all of the thousands of temporaries
   are dead at any one time. So the queries were large as well: 381 of its 417 asserts were not read, "limit: the size of a term".

## Fix

1. The list of facts shares what two of them have in common (`Facts`), so a check keeps only the end of its list, and `BodyObligations.pose` writes a
   query out when it is asked. The queries are the same, term for term.
2. A local that is not set, or whose storage ended, has one symbol that no call changes and no fact is about. No valid body reads it.

| Tests 200 to 299 (`--prove-checks`, no C compiler) | CPU | Peak memory |
| --- | --- | --- |
| v0.2.95 | stopped after 2,237 s | 20.6 GB and growing |
| with 1 | 1,230 s | 5.9 GB |
| with 1 and 2 | 964 s | 517 MB |

`tests/internal/prove-growth.test.yo` compares a body with 40 calls and one with 80, in what the obligations keep and in what the walk asks the heap for,
and lets go of a list of a million facts on a thread.
