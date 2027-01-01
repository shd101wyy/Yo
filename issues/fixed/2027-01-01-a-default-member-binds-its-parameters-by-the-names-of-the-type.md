# A default member of a trait binds its parameters by the names the member's type gives them

**Severity:** S1 (arguments are swapped without a message)

**Fixed:** v0.2.99, with `tests/trait-default-with-its-own-parameter-names.test.yo`.

**Since:** v0.2.97 at the latest; older releases were not tried.

```yo
{ println } :: import("std/fmt");
Between :: trait((between : (fn(self : &Self, by : i32, to : i32) -> i32)) ?= ((self, to, by) -> (to - by)));
A :: struct(x : i32);
impl(A, Between());
main :: (fn() -> unit)({
  println(`${A(x : i32(1)).between(i32(4), i32(1))}`);
});
export(main);
```

This prints `-3`. The first argument is `to`, so it is `3`, which the same function
gives as a member of the `impl`. A name that the type does not have
(`(me, n) -> (n * i32(2))`, or `_`) has no C function: v0.2.97 ends without a message,
v0.2.98 with E1301.

## Cause

`_materialize_default_body` (`src/evaluator/values/impl.yo`) evaluates the copy of the
default for one `impl` with a stand-in function value that had no parameter names. The
lowering (`_declare_params`, `src/evaluator/yir-build/build.yo`) then takes the labels
of the function's type as the names, and looks them up in the scope of the body.

## Repair

The stand-in has the names of the default's own parameters.
