# A verifier test without a solver is reported as passed

**Severity:** S3 (the tests run with a solver in CI; a local run without one reads as green)

## What happens

A `tests/internal/verifier*.test.yo` test that needs Z3 returns at its first line when `YO_TEST_Z3` is not `1`:

```yo ignore
if(!_have_z3(), {
  return(());
});
```

The runner counts it as passed, and nothing in the output says that it proved nothing. The `tests/internal` shards of CI
run these files that way too. The files' solver tests do run in the verify job
(`issues/fixed/2026-12-22-fifteen-verifier-test-files-never-run-with-a-solver-in-ci.md`), so the loss is in a local run:
`yo test tests/internal/verifier-law.test.yo` passes on a machine without Z3.

## Root cause

`yo test` has no skipped state: a test passes or fails. Each file has its own copy of `_have_z3` and returns in silence.
Only `verifier-fixtures.test.yo` prints `NOT VERIFIED` and the reason.

## Fix

Either every `_have_z3` prints the `NOT VERIFIED` line when it answers `false`, or `yo test` gets a skipped state that
the summary counts apart from passed. Z3 leaves CI at PROOF_KERNEL K4 (`plans/backlog/PROOF_KERNEL.md`), and these tests
with it, so the first is enough unless another test needs the second.
