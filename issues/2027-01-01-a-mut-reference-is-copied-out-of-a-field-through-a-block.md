# A `&mut` reference is copied out of a field through a block

**Severity:** S1 — two live `&mut` borrows reach one place.

**Status:** open. Since v0.2.98 or earlier. Found 2027-01-01 by the forms of [a reborrow through a field](fixed/2027-01-01-a-shared-reborrow-through-a-field-has-the-fields-own-type.md).

## Reproducer

```yo
{ println } :: import("std/fmt");
R :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(i32, p)));
main :: (fn() -> unit)({
  mut(c) := i32(7);
  mut(h) := R(c)(r : &mut c);
  (w : &mut(i32, (c, h))) = { h.r };
  h.r.* = i32(1);
  w.* = i32(2);
  println(`${h.r.*}`);
});
export(main);
```

`yo check` accepts it. `w := h.r` is E0901: the read would move the reference out of its holder. A block, whose value is the same read, asks nothing.

With `r : &mut(&(i32, p), p)` the block is refused, E0601, as v0.2.98 refuses it: the read stays the place that the field refers to (`_field_read_is_the_place_it_refers_to`, `src/evaluator/exprs/dispatch.yo`). `tests/origins/unsound/mut-of-ref-copied-out-of-a-field.yo` holds that.
