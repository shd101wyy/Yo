# A call through a local closure is read as a collection element when it is a `match` scrutinee

**Severity:** S3: a valid program is rejected with E0901 and a wrong explanation; binding the call's result to a
local first is the workaround.

Filed 2026-11-30 by lane v83-e1 (ERRORS_AS_VALUES E-1), seen while writing `tests/try.test.yo`.

## Reproducer

`tmp/fixme.yo`:

```yo
E :: enum(A, B);
main :: (fn() -> unit)({
  (g : Impl(Fn(x : i32) -> Result(i32, E))) = (x => .Ok(x));
  n := match(g(i32(1)), .Ok(v) => v, .Err(_) => i32(0));
  _m := n;
});
export(main);
```

`yo check tmp/fixme.yo` (v0.2.81 and `origin/develop` `a804ec59d`):

```text
error[E0901]: Cannot match `g(i32(1))` by value: its type `Result(i32, E)` is not implicitly copyable, so a `match` takes it by value and moves it (plans/VALUES_BY_DEFAULT.md decision 26), but it is an element of a collection, which still owns it.
  --> fixme.yo:4:14
  |
4 |   n := match(g(i32(1)), .Ok(v) => v, .Err(_) => i32(0));
  |              ^
help: match through a borrow: `match(&g(i32(1)), …)`, or `match(&mut g(i32(1)), …)` to write through the bindings
```

`r := g(i32(1)); match(r, …)` is accepted, and so is `match(f(i32(1)), …)` for a named function `f`.

## Root cause

`_scrutinee_is_projection` (`src/evaluator/exprs/match.yo`) takes every call whose callee is an atom naming a
runtime variable for an element access `xs(i)`. A runtime variable that holds a callable (a closure, an
`Impl(Fn(...))` or `fn(...)` value, a `Dyn(Fn(...))`) is called, and the call's result is a fresh value the
`match` may move. The test should ask the callee variable's type: an element access is a call on a value that is
not callable (an `Index` receiver).

## Fix

Not fixed in E-1 (outside the lane). The fix and a test (`match(g(x), …)` over a local closure, accepted and
moving the result) belong together.
