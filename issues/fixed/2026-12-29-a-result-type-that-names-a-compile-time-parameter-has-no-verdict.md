# A call whose result type names a compile-time parameter has no verdict

**Severity:** S1

`mk :: (fn(comptime(N) : usize, x : i32) -> OfSize(N))`: the caller of `mk` has no verdict. `check_bounded` of `std/spec/refine` is such a function.

The body then had no verdict of the loan-facts pass, and the tree checker alone judged it, with the holes it had in
v0.2.95. The program below was accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-result-type-names-a-compile-time-parameter.yo` (the right program of the shape is `no-verdict-result-type-names-a-compile-time-parameter-pos.yo`),
`tests/origins/unsound/no-verdict-call-whose-result-type-takes-constants.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
OfSize :: (fn(comptime(N) : usize) -> comptime(Type))(struct(a : i32));
mk :: (fn(comptime(N) : usize, x : i32) -> OfSize(N))(OfSize(N)(a : x));
main :: (fn() -> unit)({
  y_ := i32(1);
  mut(h_) := ArrayList(&i32).new();
  h_.push(&y_);
  {
    x_ := i32(7);
    mut(z_) := ArrayList(&i32).new();
    z_.push(&x_);
    h_.extend_from_slice(z_.as_slice());
  };
  println(&h_(usize(1)).*);
  s := mk(usize(3), i32(1));
  println(&s.a);
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[yir] fault type-argument: nothing binds `ctfe_result_0` of `mk` at this call
[loan-facts] no verdict on <file>: pass=skip:refused
```

## Root cause

The declared type of `mk` was made before `N` had a value, so `OfSize(N)` in it is a placeholder: a type variable that
`_ctfe_unknown` (`src/evaluator/calls/comptime-fn.yo`) names `ctfe_result_<n>`. `_binders_of`
(`src/evaluator/yir-build/calls.yo`) takes it for a binder of `mk`, and no call binds one of that name. Its type at a call is
in the call's own signature.

## Fix (v0.2.97)

`_type_args_of` reads such a variable off the call's own signature (`_seen_at`), where no name of the call binds it.
