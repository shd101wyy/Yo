# The pack's `Result` example indexes a `str` through `bytes(i)`, which no longer takes an index

**Severity:** S3. A documentation example fails `yo check`: the context pack (`pack/context.md`, "Errors and absence") teaches a spelling the compiler rejects. Nothing at runtime is affected.

- Filed: 2026-12-04 by lane v84-e3d (ERRORS_AS_VALUES E-3d), fixed in the same PR.
- Found by: `python3 scripts/check-docs.py --checks examples --changed <base>` on a branch that edits `pack/context.md`. The examples gate runs only on changed files, so develop's battery did not see it.

## Reproducer

The pack's `first_digit` example (`pack/context.md`, the `ParseError` block) as `tmp/fixme.yo`:

```yo ignore
first_digit :: (fn(s : &str) -> Result(u8, ParseError))({
  if(s.len() == usize(0), return(.Err(.Empty)));
  c := s.bytes(usize(0));
  ...
});
```

```text
error[E0603]: Argument count mismatch: expected 1 arguments, got 2
   --> tmp/pack366.yo:16:9
   |
16 |   c := s.bytes(usize(0));
   |         ^
```

## Root cause

STD_RUST_ALIGNMENT S-5 made `str.bytes()` Rust's byte iterator (no index). The indexed read is `s.as_bytes()(i)`. S-5 moved the cli-case `str-bytes-oob-panics` to `as_bytes()(i)` but not the pack example, because the docs-examples gate checks only the files a PR changes.

## Fix

The example reads `s.as_bytes()(usize(0))`. The test is the docs-examples gate on `pack/context.md` (`scripts/check-docs.py --checks examples`), which failed before the fix and passes after.
