# A construction of a struct with a constant field loses a default, and takes a positional argument for the constant

**Severity:** S2 — A program that `yo check` accepts does not compile, and a right one is refused.

**Status:** FIXED in v0.2.98. Found 2026-12-31 beside
`issues/fixed/2026-12-31-destructuring-a-struct-by-its-constant-field-emits-invalid-c.md`; the released v0.2.97 has both.

**A default.** A struct with a constant field and a field with a default:

```yo
{ println } :: import("std/fmt");
S :: struct(x : i32, tag :: i64(7), (n : i32) ?= i32(4));
main :: (fn() -> unit)({
  s := S(x : i32(1));
  println(`${s.x} ${s.n}`);
});
export(main);
```

`yo check` passes, and the C has a member without a value:

```text
error: expected expression
  ... = (__yo_t_5441530713075365233){ .__yo_v_x = 1, .__yo_v_n =  };
```

**A position.** An argument without a label is counted against all fields, the constant among them:

```yo ignore
S :: struct(tag :: i64(7), x : i32, n : i32);
s := S(i32(1), i32(4));
```

```text
error[E0601]: Incompatible types for field "tag":
- Expected: i64
- Given  : i32
```

**Cause:** the evaluator records one operand for each declared field, and the C constructor has only the fields that a
value has. When the two counts differed, the emission read the labels of the call again
(`_ctor_args_from_labeled`, `src/codegen/exprs/other-fn-call.yo`), where a default is not written.
`try_to_call_type_with_arguments` (`src/evaluator/calls/type.yo`) took argument `i` for field `i`, and so did the YIR
builder (`_ctor_parts`).

**Repair:** the emission leaves the operands of the constants out of the record, and an argument without a label fills
the next field that takes one (`positional_field_index`, `src/evaluator/types/field.yo`).

Test: `tests/struct-constant-field.test.yo`.
