# `yo test` prints the kebab-case module-name warning for the batch file it generates

**Severity:** S3 — every `yo test` run prints a warning, with a `yo fix --module-names` suggestion, about a temporary file the user did not write and cannot rename

**Found:** 2026-12-09, while probing `yo test` for the RV-6 audit of `plans/backlog/AGENT_ONLY_POSITION.md`; the v0.2.85 seed (`yo test`) and the develop-built stage 1 at `c0f1d5d87` print the same.

## Reproducer

```sh
yo init tmp/rv6/p1 --name p1 && cd tmp/rv6/p1
yo test
```

```text
tests/lib.test.yo
Using system allocator
warning: module file name `.yo_selftest_batch_1433059_1_0.yo` is not kebab-case
  --> tests/.yo_selftest_batch_1433059_1_0.yo:1:1
help: rename it `.yo-selftest-batch-1433059-1-0.yo`: `yo fix . --module-names` renames every such file and directory under the project and rewrites the imports, `[modules]` entries and `build.yo` roots that reach them
  ✓ add sums two integers
```

The same two lines (the warning and its `help:`) print for each test file, in a project, in a bare directory (`yo test one.test.yo`) and in this repository (`yo test tests/spec/pragma-no-contracts.test.yo`). The name comes from the runner (`.yo_selftest_batch_<pid>_<n>_<i>.yo`, `YO_KEEP_BATCH=1` keeps it); `yo fix --module-names` would rename a file that is deleted a moment later.

## Root cause

`warn_module_names` (`src/main.yo`, near line 1160) warns for every project-local module file the run evaluated whose name is not kebab-case, unless `_module_name_exempt` (line 1117) exempts its path. The exemption is three directory families (`/tests/cli-cases/`, `/tests/origins/corpus/`, `/issues/repros/`); the runner's generated batch, which the evaluator loads like a module, is in none of them.

## Fix sketch

`_module_name_exempt` also exempts a file whose name starts with `.yo_selftest_batch_`, the prefix that `.gitignore`, the formatter and the codegen/evaluator batch detectors already key on (`src/main.yo` near line 7957). Renaming the batch to kebab-case would touch each of those consumers, so the exemption is the smaller change.

**The test the fix adds:** a `tests/cli-cases/` case that runs `yo test` over a one-test file and has no `warning:` line in its `expected_stdout` (the stdout filter keeps `warning` lines).

## Fixed

v0.2.87, lane rv6. `_module_name_exempt` (src/main.yo) also exempts a path containing `/.yo_selftest_batch_`. Case `test-batch-file-draws-no-module-name-warning` runs `yo test` in a project (the warning fires only beside a `yo.toml`) and its golden keeps `warning` lines; the v0.2.85 seed prints the warning there.
