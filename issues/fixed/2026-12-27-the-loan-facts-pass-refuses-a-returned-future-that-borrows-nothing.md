# The loan-facts pass refuses a returned future that borrows nothing of the frame

**Severity:** S3 (only the loan-facts pass, which decides nothing yet; it blocks B4)

**Found:** 2026-12-27, by the facts gate and by the check of `./src` with the pass on.

A function that returns `Impl(Future(T))` whose body keeps only owned or `static` values is right, and the tree checker
accepts it. The pass refuses it, because it takes the future for one that holds what the call's reference arguments hold.

Reproducer, `tests/origins/unsound/future-holds-no-borrow-pos.yo`:

```bash
YO_BORROW_FACTS=1 YO_YIR=all yo check tests/origins/unsound/future-holds-no-borrow-pos.yo --std-path ./std
```

The pass reports E0911 at lines 29 and 33, where the function's argument borrows a block's local and the future outlives the
block. The same reading refuses three functions of the compiler and std (E0912, N2), each of which returns a call of a function
that makes a future:

- `std/fs/walker.yo`, `walk`
- `src/build-runner.yo`, `_manifest_stamp_entries`
- `src/version-cache.yo`, `download_version`

These are the five `pass-bug` rows of `tests/origins/facts/DISAGREEMENTS.tsv` that name this file.

**Cause:** a call read what an `Impl(...)` result holds from the callee's signature alone, and gave its one position the
origins of every reference parameter (LOAN_FACTS_PASS §4.6). `YO_BORROW_FACTS_SHOW` on the reproducer has the flow from the
argument's origin to the result at the call of `_count`. The three functions of std and the compiler are the same case.

**Fix** (2026-12-27): the callee's body says what its result holds. `result_origins` (`src/evaluator/loans/result.yo`)
follows the body's facts back from the result's position, the builder notes the answer when the body is judged
(`src/evaluator/yir-build/results.yo`), and a call that names the function carries it (`FnRef.result_holds`). With no
body to read (a function value, a member through a bound, a cycle, a body with no verdict) the old reading stands.

**Tests:** `tests/origins/unsound/future-holds-no-borrow-pos.yo` and `result-holds-*` in `tests/origins/facts/review/`, each
accepted one beside a wrong one that is still refused.
