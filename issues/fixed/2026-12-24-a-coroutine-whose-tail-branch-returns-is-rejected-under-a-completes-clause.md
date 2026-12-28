# A coroutine whose tail is a branch with `return`s is rejected under a `completes` clause

**Status:** fixed (v0.2.96)

**Severity:** S2 (a valid program is rejected, with a message about a name that the program does not hold)
**Found:** 2026-12-24, writing the tests of the double free under a run-time `ensures`

## Reproducer

```yo
c1 :: (fn(ensures(completes(c, (a, n) => (n >= i32(0))))) -> (c : Impl(Coroutine(i32)(Yield := i32, Return := i32))))(
  coro((first : i32) => {
    next := yield(first);
    match(next, 0 => return(i32(1)), _ => return(i32(2)))
  })
);
main :: (fn() -> unit)({
  mut(c) := c1();
  _ := c.resume(i32(1));
});
export(main);
```

```
error: Failed to define variable "__yo_cv_ret":
note: Variable "__yo_cv_ret" is already defined here (variable shadowing is not allowed):
```

Without the `ensures` the program compiles.

## Cause

`_completion_stmts` (`src/evaluator/builtins/gen.yo`) binds the checked result of every completion to one name,
`_CORO_RET`. The body's tail is a completion too, so the tail's binding `__yo_cv_ret := match(...)` holds the `return`s of the
arms, whose own bindings then shadow it. The splice skips the tail only when it is a `return` itself (`ends_in_return`). A
function's `ensures` gives each exit a name of its own (`_checked_exit`).

## Fix

Each checked completion binds the result to a name of its own (`_completion_stmts`), and its checks read that name. Test:
`tests/contracts-exit-after-drops.test.yo`.
