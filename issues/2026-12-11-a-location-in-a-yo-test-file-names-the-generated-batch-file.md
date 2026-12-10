# A location in a `yo test` file names the generated batch file and its reprinted line

**Severity:** S3 — a `source_location()`, a `caller_location()` default, and a baked `__yo_panic` site anywhere in a
file run by `yo test` report `tests/.yo_selftest_batch_<pid>_<n>_<i>.yo` and a line of that generated file, which is
deleted after the run; the test still runs and fails or passes correctly.

**Status:** open. Found 2026-12-11 while writing `tests/caller-location.test.yo` (C6 Generation A,
`plans/backlog/COMPTIME_METAPROGRAMMING_AUDIT.md`).

## Repro

`issues/repros/2026-12-11-a-location-in-a-yo-test-file.test.yo`. Measured 2026-12-11 with the v0.2.88 stage-1
binary on a copy of it at `tests/zz-cl-probe.test.yo`:

```
$ yo test ./tests/zz-cl-probe.test.yo --std-path ./std --parallel 1 -v | grep PROBE
PROBE tests/.yo_selftest_batch_2900470_1_0.yo:10:45 tests/.yo_selftest_batch_2900470_1_0.yo:10:200
```

The call `_here()` is line 4, column 8 of the test file, and `source_location()` line 5, column 24.

## Root cause

`yo test` compiles a generated program per batch (`src/main.yo`, the `prog_src` builder before
`.yo_selftest_batch_`). The program is the test file REPRINTED from its AST: one line per top-level expression,
after an inserted `import` line, with each test body (`TestDecl.body_src`) spliced into one arm of `main`'s `cond`
on a single line. Every token therefore carries the batch file's path and a line of the reprint: a top-level
definition's line moves by the inserted lines and by every multi-line expression above it, and a test body's
tokens all share the arm's line. Its columns are the reprint's, which equal the source's only where the printer
writes the expression as it was written.

This matters once std's `assert` and `panic` take `(loc : SourceLocation) ?= caller_location()` (C6 Generation B,
v0.2.89): a failing `assert` in a test body would print the deleted batch file's line instead of the test's.

## Fix direction

Give the body's tokens their source positions: splice each body as its source text (the byte range of the test
file) instead of the printed AST, or keep the parsed body nodes and re-anchor them, so the batch's tokens carry the
test file's path, line and column. The batch's own lines (the `main` scaffold) stay generated.

## Test

When fixed: a test whose body calls a `caller_location()` helper and asserts the returned `line` and `column`
are the body's (the shape of the repro), and that `file` is the test file's path, not a `.yo_selftest_batch_`
name.
