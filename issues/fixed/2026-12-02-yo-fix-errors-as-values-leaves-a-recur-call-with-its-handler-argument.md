# `yo fix --errors-as-values` leaves a `recur(...)` call with its handler argument, and the result does not check

**Severity:** S3 — the migration tool writes a program that fails `yo check`; the site is easy to fix by hand, and the check names it.

- Filed: 2026-12-02 by lane v84-e4a (ERRORS_AS_VALUES E-4a), converting `src/doc-command.yo` (`_collect_yo_files`) and `src/formatter.yo` (`collect_yo_files`) with the tool of E-2 (`src/fix-errors-as-values.yo`; stage 1 `yo-e3a-e6f4715a2`).
- Status: fixed by lane v84-e4a (`src/fix-errors-as-values.yo`); verified with a stage 1 of `74570657b`: the cli-case's fixture converts, `yo check main.yo` passes, and the compiled program prints the same lines as before the rewrite.

## Reproducer

```yo
{ Exception } :: import("std/error");
check_sign :: (fn(x : i32, exn : Exception) -> i32)({
  if(x < i32(0), {
    exn.throw(dyn(Box.new(String.from("negative"))));
  });
  x
});
count_down :: (fn(x : i32, exn : Exception) -> i32)({
  if(x == i32(0), {
    return(i32(0));
  });
  v := check_sign(x, exn);
  recur(v - i32(1), exn) + i32(1)
});
```

`yo fix tmp/fixme.yo --errors-as-values` converts `count_down` but writes
`(.Ok(recur((v - i32(1)), exn) + i32(1)))` with the top-down adapter
`exn := Exception(throw : (err -> unwind(.Err(err))));` in front, and
`yo check` then reports

```text
error[E0603]: Argument count mismatch: expected 1 arguments, got 2
   --> /home/yiyiwang/Workspace/Yo-wt/v84-e4a/tmp/eav-old/lib.yo:92:8
   |
92 |   (.Ok(recur((v - i32(1)), exn) + i32(1)))
   |        ^^^^^
```

## Cause

The rewrite matches a call to a converted definition through the callee the
evaluator recorded for it (`_ev_resolved_def`). `recur` names the enclosing
function and the evaluator records no callee for it, so the call is not
recognised: its handler argument stays, and the bare use of the handler
installs the adapter.

## Fix

`_ev_call` resolves `recur(...)` in a converted sync definition's own frame
(not a nested closure, which `recur` would name instead) to that definition,
so the call becomes `try(recur(...))`. The `fix-errors-as-values` cli-case
gains `count_down`, which recurs through `recur`; its `yo check main.yo` step
failed before the fix.
