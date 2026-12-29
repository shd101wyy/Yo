# An `Impl(Fn)` result written by an alias is another type than the closure returned

**Severity:** S1

`F :: Impl(Fn(y : i32) -> i32)` and `mk :: (fn() -> F)({ ...; c })`: the lowered body is refused by rule V4.

The body then has no verdict of the loan-facts pass, and the tree checker alone judges it, with the holes it had in
v0.2.95. The program below was accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-closure-of-an-alias-result.yo` (the right program of the shape is `no-verdict-closure-of-an-alias-result-pos.yo`),
`tests/origins/unsound/no-verdict-closure-type-with-a-block.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
F :: Impl(Fn(y : i32) -> i32);
mk :: (fn() -> F)({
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
  x := i32(40);
  (c : F) = (y => (x + y));
  c
});
main :: (fn() -> unit)({
  c := mk();
  println(&c(i32(2)));
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[yir] fault V4: s2: the value has type Impl(Fn(i32) -> i32) and its destination _0 has type Impl(Fn(i32) -> i32)
[loan-facts] no verdict on <file>: pass=skip:refused
```

## Root cause

A by-value slot whose declared type is a type binder (`v : T`, `-> T`) is a `ValueSlot` around the type, so that `T := &U`
stays a value. `_is_binder_declared` (`src/evaluator/types/function.yo`) called a slot so when its type is a type variable
and its spelling is a name. An `Impl(...)` is a type variable with the reserved name "Impl", so `-> F` was taken for a
binder, though the comment of `ValueSlot` says that an alias never is one. The lowering then did not see that the result
is an opaque type (`_opened`, `src/evaluator/yir-build/build.yo`) and left its hidden type open, and the evaluator did not
register the function's type with the hidden type either (`src/evaluator/calls/function-type.yo`).

## Fix (v0.2.97)

`_is_binder_declared` is false for the reserved name "Impl", so that the alias gives the slot that the spelled type gives.
