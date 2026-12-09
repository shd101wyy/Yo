# `yo test` exits 0 when it ran no test

**Severity:** S2 — a CI step `yo test <path>` stays green on a mistyped path, an over-broad `--exclude` or a pattern that matches nothing, so the gate covers nothing and says "passed"

**Found:** 2026-12-09, the RV-6 audit of `plans/backlog/AGENT_ONLY_POSITION.md` (stage A1), probed on a develop-built binary (the `yo 0.2.85`-labelled stage 1 built from develop at `c0f1d5d87`, `v86-p1p4-final`).

`yo verify` and `yo check` already fail on a path with no `.yo` file (`yo: error: verify: no .yo files found at empty`, rc 1), and the batch runner fails a batch that ran 0 of its N tests (`0 of N tests in this batch ran`). The run as a whole has no such floor: every path below prints a count of zero, or only a notice, and exits 0.

## Reproducer

```sh
mkdir -p tmp/rv6/empty && cd tmp/rv6
printf 'x :: 1;\n' > plain.yo
printf '{ assert } :: import("std/assert");\ntest("a passes", { assert(true, "t"); });\ntest("b passes", { assert(true, "t"); });\n' > one.test.yo
printf 'x :: 1;\n' > notests.test.yo
```

| Command | Output | rc |
| --- | --- | --- |
| `yo test empty` (no test file under the path) | `No test files found.` | 0 |
| `yo test plain.yo` (an explicit file that is not `*.test.yo`, a typo'd name) | `No test files found.` | 0 |
| `yo test one.test.yo --exclude one.test.yo` | `No test files found.` | 0 |
| `yo test notests.test.yo` | `notests.test.yo`, `  (no tests)`, then `Test Summary`, `0 total` | 0 |
| `yo test one.test.yo --test-name-pattern nomatch` | `Filtering tests matching: nomatch`, `(no tests)`, `0 total` | 0 |
| `yo test one.test.yo --test-name-pattern nomatch --json` | `{"event":"summary","passed":0,"failed":0,"total":0}` | 0 |
| `yo test one.test.yo --shard 5/9` | `shard 5/9: 0 of 1 files`, `No test files found.` | 0 |
| `yo build test` where the `test` step's root holds no test file | `No test files found.` | 0 |

A mistyped test path, as opposed to a missing one, is the likeliest of these: `yo test nonexistent.test.yo` exits 1 (`file or directory not found`), `yo test plain.yo` exits 0.

## Root cause

The runner prints a summary of what it ran and derives its exit code from the failures only. There is no comparison between what the invocation asked for (a path, a pattern, a shard) and what it found, so "found nothing" and "found everything and it passed" differ only in the printed count. `--list` over nothing is a listing, not a gate, and is left alone.

## Fix sketch (not done in the audit lane)

The run exits non-zero when it ran zero tests, with the text `yo: error: test: no test ran (0 files / 0 tests matched <path>, pattern, shard)`. A shard that is empty only because `n` exceeds the file count stays 0 when other shards ran tests (it is the one legitimate empty run), and `--allow-empty` is the explicit opt-out for a pattern that is expected to match nothing. The summary line prints `N of M declared tests ran`, so the denominator is visible.

**The test the fix adds:** one `tests/cli-cases/` case per row above, each with the `expected_rc` of 1 and the error line; `tests/cli-cases/test-shard-beyond-the-file-count` pins the one rc 0.

## Fixed

v0.2.87, lane rv6. `run_test` (src/main.yo) returns `test: no test ran: ...` (rc 1) when no test file is found, when every file is skipped by a pragma, and when the run's total is zero (no test declared, or `--test-name-pattern` matched none). The one empty run left at rc 0 is a `--shard i/n` past the end of the file list, which says the other shards run the files; `--list` stays a listing. No `--allow-empty` flag: no caller needs one. `build test` inherits it through its child `yo test`. Cases: `tests/cli-cases/test-an-empty-directory-is-an-error`, `test-a-non-test-file-is-an-error`, `test-excluding-every-file-is-an-error`, `test-a-file-with-no-test-is-an-error`, `test-a-pattern-matching-nothing-is-an-error` (and `-under-json-`), `test-shard-beyond-the-file-count`, `build-test-step-over-an-empty-root-is-an-error`.
