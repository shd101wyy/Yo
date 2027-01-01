# A `comptime_assert` over an associated function checks nothing

**Severity:** S1: a false condition is accepted without a word.

**Since:** v0.2.98 at the latest; older releases were not tried.

```yo
{ println } :: import("std/fmt");
W :: struct(c : i32);
impl(W, size : (fn() -> usize)(usize(4)));
main :: (fn() -> unit)({
  comptime_assert(W.size() == usize(5));
  println("ok");
});
export(main);
```

It compiles and prints `ok`.

| Condition | Answer |
| --- | --- |
| `W.size()`, `W.sized(usize(4))`: a function without `self`, of an `impl` | accepted |
| the same of a trait, `W.size()` and `(W <: Tr).size()` | accepted |
| the same of a generic type, `G(i32).size()` | accepted |
| in a function over `X`: `X.size()`, `(X <: Tr).size()`, `x.meth()` | accepted |
| a plain function `f()`, a method `w.meth()`, a local, a field | E1101, "is a run-time value" |
| a constant, `W.K` and `X.K` | checked |

## Workaround

`assert` of `std/assert`, which checks it when the program runs.

## Cause

`_run_undecided_condition` (`src/evaluator/builtins/comptime-assert.yo`) looks for the part of
an undecided condition that only the running program has, and raises E1101 when it finds one.
An associated function is not found (`_run_time_part` takes `T.name(…)` for a construction),
and a condition without such a part passes.

## Recommendation

A condition that is still not known when nothing in the body is open is an error, whatever its
parts are.
