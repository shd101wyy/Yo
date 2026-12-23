# `yo check a.yo b.yo` counts the valid `b.yo` as failed when `a.yo` before it failed

**Severity:** S3 — the exit code is right, since a file did fail, but the count is wrong and the `load` line of the failing file is printed during the next file's turn.

- Filed: 2026-12-23, found by the lane `v0293/ensures-flag-restore` beside its task.
- Status: open, cause read in the code.

## Reproducer

`a.yo`:

```yo ignore
main :: (fn() -> unit)({
  nosuch();
});
export(main);
```

`b.yo`:

```yo
main :: (fn() -> unit)({});
export(main);
```

## Observed

`yo check a.yo b.yo` reports the E0401 of `a.yo`, then:

```text
check: b.yo — evaluator OK
check: 0/2 file(s) passed
yo: error: check: 2 file(s) failed evaluator coverage
```

`yo check b.yo a.yo` prints `1/2 file(s) passed`.

## Root cause

`check_single_file` (`src/cli.yo`) returns `false` as soon as `mm_load_file` fails. The failed file's functions are
already in `g_verify_tasks`, and only `_run_contract_verification`, after that return, takes them out. The next file
that loads takes them with its own, finds a function whose body did not load, and returns `false` for itself.

## Fix

Take the failed file's tasks before the early return, without a second report of the same error. The test is the
reproducer as a cli-case that expects `check: 1/2 file(s) passed`.
