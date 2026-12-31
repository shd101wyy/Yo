# Destructuring a struct that has a constant field, by that field's name, emits invalid C

**Severity:** S2 — A program that `yo check` accepts does not compile.

**Status:** FIXED in v0.2.98. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ println } :: import("std/fmt");
S :: struct(x : i32, tag :: i64(7));
main :: (fn() -> unit)({
  s := S(x : i32(1));
  { x, tag } := s;
  println(`${x} ${tag}`);
});
export(main);
```

**Output:**

```text
error: no member named '__yo_v_tag' in 'struct __yo_t_3062292671305494581_struct'
  int64_t __yo_v_tag = __yo_v_s.__yo_v_tag; // Destructuring tag
yo: error: compile: C compiler failed (exit 1)
```

**Expected:** `1 7`, or an error that a constant field is read as `S.tag` and is not part of a value.

**Cause, as far as known:** the C struct has no member for a `::` field. The fix of
`issues/fixed/2026-12-25-a-constant-field-read-off-its-struct-type-at-run-time-emits-invalid-c.md` gave the member
access (`s.tag`, `S.tag`) the field's value through `declared_field_value` (`src/evaluator/types/field.yo`); the
destructuring path (`src/evaluator/exprs/destructuring-assignment.yo`) does not use it and codegen emits a member
read. `tests/struct-constant-field.test.yo` has no destructuring case.

## Repair

A constant of a type is no part of a value, so a destructuring that runs and a pattern refuse its name (E0406), and
the message says how to read it: `S.tag`. This holds for the renamed and the `mut` form and for a pattern that
compares the constant, which emitted the same invalid C. A spread, `{ ... } := s`, takes the fields the value has.
`{ x, tag } :: s` stays: while compiling, the constant is a value like the others.

Test: `tests/struct-constant-field.test.yo`.
