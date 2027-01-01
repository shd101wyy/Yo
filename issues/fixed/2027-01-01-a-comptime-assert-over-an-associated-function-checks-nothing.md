# A `comptime_assert` over an associated function checks nothing

**Severity:** S1: a false condition is accepted without a word.

**Fixed:** v0.2.100, with `tests/comptime-assert-undecided.test.yo`.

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
| `f()` of a plain function in an instance of a generic function, of one over a compile-time number, or with an `Impl(Fn(…))` parameter | accepted |
| `unsafe(p.*)` of a compile-time pointer, in a body that runs | accepted |
| a plain function `f()` elsewhere, a method `w.meth()`, a local, a field | E1101, "is a run-time value" |
| a constant, `W.K` and `X.K` | checked |

## Cause

`_run_undecided_condition` (`src/evaluator/builtins/comptime-assert.yo`) looks for the part of
an undecided condition that only the running program has, and raises E1101 when it finds one.
An associated function is not found (`_run_time_part` takes `T.name(…)` for a construction),
and a condition without such a part passes. In a body of a generic function nothing was
asked at all, neither in the definition nor in an instance.

## Repair

A condition that is not known where nothing in the body is open is an error. An instance has
nothing open when its type parameters, its compile-time parameters and the types of its other
parameters are known in its scope (`_body_has_nothing_open`). A call through a type is a
run-time value when what it calls is a function that runs.
