# `size_of` of a struct counts its constant fields

**Severity:** S2 — `size_of(struct(tag :: i64(7), x : i32, y : i32))` is 16 where the value has 8 bytes, so a container allocates too much and a byte copy sized by it reads past its source.

Found by the layout assertions (`YO_LAYOUT_CHECK`) on `tests/constructor-argument-order.test.yo`.

```yo
{ println } :: import("std/fmt");
Tagged :: struct(tag :: i64(7), x : i32, y : i32);
main :: (fn(io : Io) -> unit)(println(`${size_of(Tagged)} ${align_of(Tagged)}`));
export(main);
```

Printed `16 8`; the emitted C struct has the members `x` and `y`, 8 bytes aligned to 4.

## Root cause

A constant field and a `comptime` field are in the type's field list, marked by `register_struct_field_comptime_flags`.
The C declaration leaves them out (`get_runtime_struct_fields`, `src/layout/shape.yo`); `get_size_of_type` and
`get_alignment_of_type` (`src/types/utils.yo`) walked the whole list.

## Fix

Both walk `_stored_field_types`, the fields that are not marked. Test: `tests/size-of-declared-types.test.yo`.
