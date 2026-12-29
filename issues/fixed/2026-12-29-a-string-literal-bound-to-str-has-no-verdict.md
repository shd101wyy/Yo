# A string literal bound to a `str` leaves the body without a verdict

**Severity:** S1

**Status:** fixed in v0.2.97: a variable declared `str` is E0619
(`issues/fixed/2026-12-29-an-annotated-str-local-holds-a-borrow-that-no-checker-sees.md`).

`(a : str) = "abc"`, and `(a : str) = s.slice(1, 3)` with `s :: "abc"`.

The body then has no verdict of the loan-facts pass, and the tree checker alone judges it, with the holes it had in
v0.2.95. The program below is accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-string-literal-bound-to-str.yo` (the right program of the shape is `no-verdict-string-literal-bound-to-str-pos.yo`),
`tests/origins/unsound/no-verdict-slice-of-a-compile-time-string.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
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
  (a : str) = "abc";
  println(&a.len());
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[yir] fault V4: s0: the value has type &str and its destination _1 has type str at s0
[loan-facts] no verdict on <file>: pass=skip:refused
```

## Root cause

The evaluator accepts an unsized `str` as the type of a binding and gives the variable that type, while the value is a
`&str`. The lowered form then assigns a reference to a place of type `str`, which rule V4 refuses. The C is right because both
are one C type. The annotation is an error now, as `str` is unsized.
