# `yo check` reports a good file as failed when the file before it failed

**Severity:** S3 — the count of passed files is wrong and the errors of one file are printed under the next; the exit code is right

**Status:** fixed in v0.2.94 (DEFAULT_ON_VERIFICATION S6c, `check_single_file` in `src/cli.yo`).

## Reproducer

`a.yo`:

```yo ignore
is_small :: (fn(x : i32, ensures(!r || (x < i32(10)))) -> (r : bool))(x < i32(10));
f :: (fn(n : i32) -> i32)({
  ghost(k := is_small(n));
  n
});
export(f);
```

`b.yo`:

```yo
g :: (fn(n : i32) -> i32)(n);
export(g);
```

```text
$ yo check a.yo b.yo
error[E0928]: 'is_small' has a contract, ...
check: b.yo — evaluator OK
  load     fn@a.yo:2 [verify+] — the body did not load, so nothing runs it: ...
check: 0/2 file(s) passed
```

`yo check b.yo` alone passes. Expected: `1/2 file(s) passed`.

## Root cause

A file's functions are registered while it loads and taken by `_run_contract_verification` after a file that loaded. After a
file that failed, nothing took them, so the next file's run reported their load errors as its own.

The load error was printed there although the first file's own diagnostic had already shown it: the same error twice.

## Fix

`check_single_file` takes the registered functions after a file that failed too, and `_run_contract_verification` leaves out a load
error that the file's own diagnostic holds. On develop the second copy came only when another file followed; a file checked alone
printed its error once.

## Test

`tests/cli-cases/check-prints-the-error-of-a-failed-file-once`: `a.yo` alone, then `a.yo b.yo`. Without the fix the error stands twice
and the count is `0/2`. Also `tests/cli-cases/a-clause-that-never-runs-cannot-call-a-contracted-function`: row 20 is the good file after
eighteen that fail, and the last line of the golden is `1/19 file(s) passed`.
