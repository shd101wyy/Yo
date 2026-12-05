# An `if` whose compile-time-true arm returns a `Result` is E0617

**Severity:** S1 — the compiler could not be compiled for Windows. `src/build-runner.yo`'s `if(platform == Platform.Windows, { return(.Ok(())); });` was E0617 under `--target x86_64-pc-windows-msvc` and `aarch64-pc-windows-msvc`. Develop's "Cross-emit suite compiler (windows-x64, windows-arm64)" jobs and every Windows test shard that waits on them were red from E-4b (#2277, d4141d336) on. Any program that guards an early `return` of a `Result` with a compile-time condition hits this.

- Filed: 2026-12-05 by lane v84-devred (native runs 47439871060 … 47499614119).
- Status: fixed on `fix/v84-devred-2` (`src/evaluator/exprs/begin.yo`, `_evaluated_branch_always_exits`).

## Reproducer

```yo
skip :: (fn() -> Result(unit, i32))({
  if(true, {
    return(Result(unit, i32).Ok(()));
  });
  Result(unit, i32).Err(i32(3))
});
main :: (fn() -> unit)({
  _s := skip();
});
export(main);
```

`yo check tmp/fixme.yo` (develop 6ec9e7aec):

```text
error[E0617]: This statement drops a Result: its value is never used. Handle it (match, ?), await a future with io.await(...), or discard it on purpose with `_ := ...;`.
  --> tmp/fixme.yo:2:3
  |
2 |   if(true, {
  |   ^^
```

The develop job (native run 47499614119):

```text
error[E0617]: This statement drops a Result: its value is never used. ...
    --> /home/runner/work/Yo/Yo/src/build-runner.yo:453:5
453 |     if(platform == Platform.Windows, {
```

On Linux the condition is compile-time false, so `yo check ./src` and every Linux build passed.

## Root cause

The `cond` evaluator skips arms whose condition is compile-time false, and it stops at a compile-time-true condition. Only the returning arm is left, so the `cond` takes its all-control-flow branch. Its type is the function's return type, `Result`, and its info records the `Return` flow. E0617 (`begin.yo`) exempts a statement that always exits through `_stmt_always_exits`, which reads the SOURCE form (`issues/fixed/e0617-rejects-a-statement-whose-every-path-returns.md`). In source the `if` still has its implicit `true => ()` arm, so the exemption missed it, and the statement's `Result` type was reported as dropped.

## Fix

`_evaluated_branch_always_exits` asks the evaluator for its verdict as well. A `cond` or `match` statement (an `if` through its recorded expansion) whose info carries a control flow took the all-control-flow branch: every arm the evaluator kept leaves the block, so the statement produces no value. A `cond` whose arms produce a value records no control flow, so a dropped `Result` arm is still rejected.

## Regression test

`tests/cli-cases/check-must-use-ignores-exiting-statements`: the fixture gains `skip`, with the `if(true, { return(...); })` statement. The first diagnostic must still be the dropped `reserve(false, false);` (`main.yo:31`). Before the fix it was the `if` (`main.yo:23`).
