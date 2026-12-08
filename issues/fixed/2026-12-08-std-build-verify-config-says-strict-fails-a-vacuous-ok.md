# `std/build.yo`'s `VerifyConfig.strict` says `--strict` fails a vacuous `ok`

**Severity:** S3: a wrong doc comment. A reader of the build API is told that a strict verify step fails on a function with no obligations. It does not.

**Status: FIXED** 2026-12-08, in the PR that recorded DEFAULT_ON_VERIFICATION D11. Found by the advisor while reading for that verdict.

## Symptom

`std/build.yo`, `VerifyConfig.strict`:

```text
/// Pass `--strict` (a vacuous `ok` with zero obligations fails, see
/// docs/en-US/FORMAL_VERIFICATION.md §Strict mode).
```

## Root cause

The comment predates the strict deny set. `--strict` is `--deny assumed,outside-subset,unproven,infeasible` (`src/main.yo`, the verify option parser). The manual says `vacuous` "is not an outcome", and "neither `--strict` nor `--deny` fails on it". The comment was never updated.

## Fix

The comment now lists the four outcomes `--strict` denies and says that a vacuous `ok` passes. Once DEFAULT_ON_VERIFICATION S2b and S6a add `trivial` and `unspecified` to the set, the comment changes with them.

## Test

None. The change is to a doc comment only, with no behaviour to test. The behaviour it describes is already covered by the manual's strict-mode examples and `tests/cli-cases`.
