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

**Cause:** not traced. It looks as if the hidden type of `Impl(Future(T))` is taken, from the signature alone, to hold what every
reference parameter holds; what the returned future really holds is known once its function's body is evaluated.

**Owner:** the B4 work on returned futures (`v0295/b4-errors`).
