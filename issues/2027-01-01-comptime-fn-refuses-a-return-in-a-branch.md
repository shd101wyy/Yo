# `comptime_fn` refuses a function with a `return` in a branch

**Severity:** S3: a valid function has no compile-time version. Written with `comptime(...)` parameters the same body runs at compile time.

Found on 2027-01-01 in the sweep of the manual for v0.3.0, with a compiler of that base.

```yo ignore
pick :: (fn(n : i32) -> i32)({
  if(n > i32(3), {
    return(i32(9));
  });
  i32(3)
});
NINE :: comptime_fn(pick)(i32(4));
```

```text
error: comptime_fn: Failed to create compile-time version of function. The function body cannot be evaluated at compile time.
  --> tmp/fixme.yo:7:21
```

With `(fn(comptime(n) : i32) -> comptime(i32))` and the same body, `pick(i32(4))` is `9`. Without the early `return`,
`if(n > i32(3), i32(9), i32(3))`, `comptime_fn` accepts the function.

## Cause

Not found in full. `evaluate_comptime_fn` (`src/evaluator/builtins/comptime-fn.yo`) asks `analyze_ctfe_capability`
(`src/evaluator/ctfe/ctfe-analysis.yo`), which evaluates the body with unknown arguments and turns every failure into `.None`: the error that it met
is lost, and the message cannot say what in the body is at fault.

## Direction

Keep the error of the analysis and print it below the message. Then the cause for this body can be read. `docs/en-US/CTFE.md` names the limit.
