# A constant field read off its struct type at run time emits invalid C

**Severity:** S2 — a program that `yo check` accepts does not compile.

**Status:** fixed 2026-12-29 (v0.2.97). Test: `tests/struct-constant-field.test.yo`.

Found while writing `tests/size-of-declared-types.test.yo`; the same on develop at `29e52ed805`.

```yo
{ println } :: import("std/fmt");
K :: struct(tag :: i64(7), x : i32);
main :: (fn(io : Io) -> unit)({
  k := K(x : i32(1));
  println(`${k.x} ${K.tag}`);
});
export(main);
```

```
error: unexpected type name '__yo_t_15277567695744244280': expected expression
    yo_id_4504743447219474609000000(__yo_t_15277567695744244280.__yo_v_tag, (&(__yo_tpl_183033)));
```

## Root cause

`K.tag` is a compile-time value and the C struct has no such member. In a run-time expression the read is not replaced by
the constant, and codegen emits a member access on the C name of the type. The read off a value of the struct is
`issues/fixed/2026-12-23-a-comptime-struct-field-read-off-a-run-time-value-emits-invalid-c.md`: there the field is `comptime`
and belongs to one value. Here it is one constant for the type, so the read can always be folded.

The same field read off a value (`x := k.tag`, `k.tag + 1`, `h.*.tag`) failed in the same way, by the same cause: the
evaluator gave both reads the type of the field and no value.

## Fix

`declared_field_value` (`src/evaluator/types/field.yo`) is the value a `::` field has in its type. Both arms of the member
access (`src/evaluator/exprs/property-access.yo`) give it to the read, and every emitter writes a known value as a
constant. An object that is computed (`make().tag`) still runs (`ast_expr_computed_object`).
