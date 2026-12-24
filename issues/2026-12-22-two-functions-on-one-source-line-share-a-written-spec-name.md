# Two functions that start on one source line share one written-spec name

**Severity:** S3 — the written-spec rule can report the second function under the first one's name, and one baseline line then covers both

## Reproducer

In a package that has a `spec-baseline.tsv`:

```yo ignore
Ops :: .{ first : (fn(x : i32) -> i32)({ return(x); }), second : (fn(x : i32) -> i32)({ return(x); }) };
```

Both functions owe a written spec. The rule names both `Ops.first`, so it reports one error, and a baseline line for `Ops.first`
waives `second` too. `yo fmt` breaks a function body with a statement over several lines, so formatted source reaches this only
with short bodies.

## Root cause

A verify task's id is `<head>@<module>:<row>` (`VerifyTask.fn_id`), with no column unless the function is a member written as an
arrow. `_spec_name_index` (`src/verifier/driver.yo`) is therefore keyed by the row, and the first literal of a row takes it.

## Fix

Give every task id its column and key the index by row and column. The id is also what the Z3 tests' expected reports print, so
those change with it.
