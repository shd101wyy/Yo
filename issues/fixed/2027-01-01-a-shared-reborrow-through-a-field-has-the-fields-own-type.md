# A shared reborrow through a field has the field's own type

**Severity:** S2 — a right program is refused.

**Status:** FIXED in v0.2.99. Only the v0.2.99 tree had it, from the repair of [a reference given for a type parameter](2026-12-31-a-field-typed-by-a-type-parameter-loses-a-reference-at-a-reference-to-a-reference.md) on; no release did.

## Reproducer

```yo
R :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(&(i32, p), p)));
K :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(m : &(&(i32, p), p)));
main :: (fn() -> unit)({
  a := i32(7);
  mut(c) := &a;
  h := R((a, c))(r : &mut c);
  _k := K((a, c, h))(m : &h.r.*);
});
export(main);
```

```
error[E0601]: Incompatible types for field "m":
- Expected: &&i32
- Given  : &mut &i32
```

The same through a local (`r := &mut c; &r.*`) was accepted.

## Root cause

`h.r.*` with a reference field `r` is the node `h.r` with its label at the star. Where a position wants a reference, the read rule turns a field's read into the reference that the field holds. It knew a read that is still a place by its type alone, and took `h.r.*` for a bare `h.r`, so `&h.r.*` was the field's `&mut &i32` and not a new `& &i32`.

The rule asks whether the label stands at a star (`_field_read_is_the_place_it_refers_to`, `src/evaluator/exprs/dispatch.yo`).

Test: `tests/reference-field-reborrow.test.yo`; `tests/origins/unsound/outer-borrow-field-shared-inner-whole.yo` is E0923 again.
