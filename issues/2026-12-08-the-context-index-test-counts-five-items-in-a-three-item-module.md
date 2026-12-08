# The context-index test counts five items in a three-item module

**Severity:** S3 — `tests/internal/context-index.test.yo` fails on develop. "context_index_ensure: round-trip, barrel origin=, reuse without refresh, byte-identical rebuild" asserts that the fixture module `t/alpha_api` has 3 items, and the index reports 5. `yo context --list` may overstate a module's item count the same way.

Filed 2026-12-08 by lane v86-e5 (ERRORS_AS_VALUES E-5), which ran this file as a conflicted file of its rebase onto develop `bfadf49ba`. The failure does not come from E-5.

## Reproducer

Develop's own file (`git show bfadf49ba:tests/internal/context-index.test.yo`), run with a stage 1 of develop's `src/` (P-2's final binary, the `bfadf49ba` sources):

```bash
yo test tests/internal/context-index.test.yo --parallel 1 -v
```

```
  ✗ context_index_ensure: round-trip, barrel origin=, reuse without refresh, byte-identical rebuild
    alpha has 3 items, got 5 (at file:///…/std/assert.yo:39:17)
```

E-5a's version of the file (the `Exception` handler removed) fails the same way with the same binary, and so does E-5b's stage 1. Every other test in the file passes.

The fixture module is:

```yo ignore
//! Alpha: the fixture's defining module.
alpha_add :: (fn(a : i32, b : i32) -> i32)((a + b));
Alpha :: struct(v : i32);
ALPHA_LIMIT :: 10;
export(alpha_add, Alpha, ALPHA_LIMIT);
```

The test's earlier assertions find `alpha_add` (a fn), `Alpha` (a type) and `ALPHA_LIMIT` (a constant), each in `t/alpha_api`. The two extra items are counted in `ContextIndexModule.items` (`src/doc/context-index.yo`).

## Root cause

Not investigated. Since E-4d (`b9ce676e7`), only #2343 (P-2 process/env) touched `src/doc/context-index.yo`, `src/context-command.yo` and this test, with one-line `&str` edits. The count may come from what the evaluated module now exposes for `Alpha`, for example generated members. The first step is to print the module's entries in the test and compare them with E-4d's binary.

## Test

`tests/internal/context-index.test.yo` is the test. It fails now and passes when the count is 3 again, or when the test is corrected if 5 turns out to be right.
