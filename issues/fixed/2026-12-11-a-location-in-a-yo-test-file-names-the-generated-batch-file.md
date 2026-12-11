# A location in a `yo test` file names the generated batch file and its reprinted line

**Severity:** S3. A baked `__yo_panic` site, a compile diagnostic and (with C6 Generation A) a `source_location()`
or `caller_location()` anywhere in a file run by `yo test` reported `.yo_selftest_batch_<pid>_<n>_<i>.yo` and a
line of that generated file, which is deleted after the run. The test still ran, and failed or passed correctly.

**Status:** fixed 2026-12-11 on `v0288/batchloc`. Found 2026-12-11 while writing `tests/caller-location.test.yo`
(C6 Generation A, `plans/backlog/COMPTIME_METAPROGRAMMING_AUDIT.md`).

## Repro

`tests/cli-cases/test-locations-name-the-test-file/fixture/where.test.yo` and
`tests/cli-cases/test-diagnostic-names-the-test-file/fixture/bad.test.yo`. The output from a develop-built stage 1:

```text
$ yo test where.test.yo --parallel 1 --disable-sanitize -v
  ✗ a panic in a test body names the test file
    a body panics (at ./.yo_selftest_batch_1116328_1_0.yo:8:40)
  ✗ a panic in a helper names the test file
    a helper panics (at ./.yo_selftest_batch_1116328_1_0.yo:1:25)
$ yo test bad.test.yo --parallel 1 --disable-sanitize
  --> ./.yo_selftest_batch_1113127_1_0.yo:7:41
```

The body's panic is line 3, column 3 of `where.test.yo`, and the type error is line 2, column 4 of `bad.test.yo`.
After the fix the same runs print `(at where.test.yo:3:3)`, `(at where.test.yo:1:25)` and `--> bad.test.yo:2:4`.

## Root cause

`yo test` compiled a generated program per batch (`src/main.yo`, the `prog_src` builder). That program was the
test file REPRINTED from its AST: one line per top-level expression, after an inserted `import` line, with each
test body (`TestDecl.body_src`) spliced into one arm of `main`'s `cond` on a single line. The runner wrote it to
`.yo_selftest_batch_<pid>_<n>_<i>.yo` and compiled that file. Every token therefore carried the batch file's path
and a line of the reprint: a top-level definition's line moved by the inserted lines and by every multi-line
expression above it, and a test body's tokens all shared the arm's line. Its columns were the reprint's.

The same tokens feed every location the compiler reports: the `file:line:col` baked into a `__yo_panic`, the
`-->` line of a diagnostic, the C `#line` directives, and `source_location()`. This would matter more once std's
`assert` and `panic` take `(loc : SourceLocation) ?= caller_location()` (C6 Generation B, v0.2.89): a failing
`assert` in a test body would print the deleted batch file's line instead of the test's.

## Fix

The runner compiles the test file itself with the internal flag `--test-harness <ordinals>`: the 0-based
positions, among the file's top-level `test(...)` forms, of the batch's tests. After parsing the file,
`test_harness_program` (`src/main.yo`) keeps the file's top-level expressions as parsed, drops every `test(...)`,
the file's own `main` and `main` in an `export`, and appends a generated `main` whose `YO_TEST_INDEX` arms hold
the selected tests' body nodes. No source text is reprinted and no `.yo` file is written, so every token keeps the
test file's path, line and column. The generated scaffold's tokens are `auto-generated://`, which keeps its
`__yo_test_*` binders legal. The class-1 (E0611) exemption that matched the batch file's name now asks whether
the module is the one compiled with `--test-harness` (`is_test_harness_module`, `src/evaluator/memory-safety.yo`).
The parser-minted-names line (`// yo-batch-minted:`) and `collect_minted_yo_names` existed only for the
reprint and are gone.

## Test

`tests/cli-cases/test-locations-name-the-test-file/` (a panic in a test body and in a helper the test calls) and
`tests/cli-cases/test-diagnostic-names-the-test-file/` (a type error in a test body): each location names the test
file and its own line and column. Both GOLDEN-DIFF under a develop-built binary, whose `(at …)` and `-->` lines
name `.yo_selftest_batch_*.yo`.
