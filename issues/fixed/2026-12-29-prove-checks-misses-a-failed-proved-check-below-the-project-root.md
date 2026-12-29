# `yo test --prove-checks` misses a failed proved check when it runs below the project's root

**Severity:** S2 (a net that looks for false proofs stays silent). CI runs it from the root, where it works.

**Found:** 2026-12-29, develop 7aab056336. **Fixed:** v0.2.97.

## Reproducer

With a test whose proved `ensures` is false when it is reached. The fixture of
`tests/cli-cases/test-prove-checks-below-the-root` has one: two parameters that `unsafe(...)` makes one place.

```bash
cd tests/cli-cases/test-prove-checks-below-the-root/fixture
yo test sub/names.test.yo --prove-checks -v         # "a proved check failed: ..."
cd sub && yo test names.test.yo --prove-checks -v   # only "ensures failed: ..."
```

The second command prints the failure as an ordinary one.

## Root cause

The failing program names the place from the root of the project (the directory with its `yo.toml`: `sub/names.test.yo`),
wherever the command runs. `proved_check_that_failed` (`src/verifier/prove.yo`) gives that name to `_canonical_place`,
which resolves a relative path from the working directory. The two spellings of the place differ, so the place is
not found among the proved ones.

## Fix

The places that are watched are kept as the program prints them (`_printed_place`, over `source_display_path`), so its
text is looked up as it is. A place that the text names from the working directory is found too.

Tests: "a proved check that fails is found when the command runs below the root of the package"
(`tests/internal/prove-report.test.yo`) and `tests/cli-cases/test-prove-checks-below-the-root`, for which
`scripts/cli-diff-test.sh` has the option `cwd=`.
