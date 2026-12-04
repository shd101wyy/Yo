# The pack's errors-as-values example indexes `str.bytes`, which is an iterator now

**Severity:** S3 — `pack/context.md`'s `ParseError` example, the program `yo context` prints for agents, failed `yo check` with E0603

Found by GENERIC_CONTRACT_MODEL GCM-0b (`scripts/check-docs.py --changed` checks the pack's examples when the pack changes).

## Reproducer

The `first_digit` example of `pack/context.md` ("Errors" section), checked with a develop stage-1 (`8dcba322d`):

```text
error[E0603]: Argument count mismatch: expected 1 arguments, got 2
   --> tmp/pack366.yo:16:9
   |
16 |   c := s.bytes(usize(0));
   |         ^
```

## Cause

STD_RUST_ALIGNMENT S-5 (#2259) made `str.bytes()` the borrowing byte iterator (Rust's) and moved
indexing to `as_bytes()(i)`. The example kept the old `s.bytes(i)` spelling; the docs gate checks
only the files a PR changes, so it stayed red until a later PR touched the pack.

## Fix

The example reads `s.as_bytes()(usize(0))`. `scripts/check-docs.py --checks examples` over the pack
passes.
