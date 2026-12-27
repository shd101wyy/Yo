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

## Cause (from reading the code)

Each check got a query of its own with a copy of all facts of its path and of the declarations of all variables they name, and all queries of a body
were kept until its walk ended. The facts of one test stay in the state after it, so a body with twice the checks holds four times as much. Each state
had its own copy of the list of facts as well.

## Fix

The list of facts shares what two of them have in common (`Facts`), so a check keeps only the end of its list, and `BodyObligations.pose` writes a
query out when it is asked. The queries are the same, term for term. Test: `tests/internal/prove-growth.test.yo`, a body with 40 calls and one with 80.
@@FACTS@@
