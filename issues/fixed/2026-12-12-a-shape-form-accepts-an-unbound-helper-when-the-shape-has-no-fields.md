# A shape form accepts an unbound helper, or a function of another shape, when the shape has no fields

**Severity:** S3. A wrong program is accepted. `Type.fold_fields(&e, i32(7), no_such_function)` over a
struct without fields, or over an enum whose variants have no payload, type-checks and evaluates to
`i32(7)`. So does a helper of the wrong shape. The form checked its helper only through the calls it
wrote, and a shape with no field writes none. Adding a field then turns the line into an error.

- Filed: 2026-12-12 (VERDICTS-116 §7 F2, probe `p8`; RF-1a, #2426).
- Status: fixed in RF-1b (v0.2.89).

## Reproducer

`issues/repros/2026-12-12-a-shape-form-accepts-an-unbound-helper-when-the-shape-has-no-fields.yo`:

```yo
{ assert } :: import("std/assert");
Empty :: struct();
Unit :: enum(A, B);
not_a_helper :: (fn(x : i32) -> i32)(x);
main :: (fn() -> unit)({
  e := Empty();
  assert(Type.fold_fields(&e, i32(7), no_such_function) == i32(7), "an unbound helper");
  assert(Type.fold_fields(&e, i32(7), not_a_helper) == i32(7), "a function of another shape");
  u := Unit.A;
  assert(Type.fold_fields(&u, i32(7), no_such_function) == i32(7), "an enum without payloads");
});
export(main);
```

Before the fix, `yo check` passed (`— evaluator OK`).

## Root cause

`evaluate_shape_form` (`src/evaluator/builtins/derive.yo`) checked only that the helper operand was
spelled as a name. The name was resolved, and its parameter count checked, only inside the calls the
lowering wrote, and an empty shape writes none.

## Fix and test

`_shape_form_helper_type` resolves the helper at every form, whether or not the shape calls it. An
unbound name reports its own E0404. A value that is not a function, or a function without the form's
number of parameters, is E0636. A `try_build` helper whose result is not a `Result` is also E0636. The
test is "a shape form checks every operand, whether or not the shape uses it" in
`tests/shape-forms.test.yo`.
