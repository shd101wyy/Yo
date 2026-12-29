# `yo test --prove-checks` misses a failed proved check when it runs below the project's root

**Severity:** S2 (a net that looks for false proofs stays silent). CI runs it from the root, where it works.

**Found:** 2026-12-29, develop 7aab056336.

## Reproducer

In a checkout, with a test whose proved `ensures` is false when it is reached (any test of
`tests/cli-cases/test-prove-checks-does-not-prove-over-unsafe-code/fixture/promises.test.yo` on a compiler
without the repair of
[this issue](fixed/2026-12-29-a-check-is-proved-over-a-callee-that-writes-through-its-own-raw-pointer.md)):

```bash
yo test ./tests/cli-cases/<case>/fixture/promises.test.yo --prove-checks -v   # "a proved check failed: ..."
cd tests/cli-cases/<case>/fixture && yo test promises.test.yo --prove-checks -v   # only "ensures failed: ..."
```

The second command prints the failure as an ordinary one.

## Root cause

The failing program names the place from the root of the project (`tests/cli-cases/<case>/fixture/promises.test.yo:12:54`),
wherever the command runs. `proved_check_that_failed` (`src/verifier/prove.yo`) gives that name to `_canonical_place`,
which resolves a relative path from the working directory. The two spellings of the place differ, so the place is
not found among the proved ones.

## Fix

Resolve the program's name for a place from the project's root, as the one who printed it did (`source_display_path`).
