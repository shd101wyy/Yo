# A container field of a declared holder refuses the holder's own origin

**Severity:** S2 — a right program is refused, and the same program with the origin left elided is accepted, so declaring the origin takes a capability away.

- Filed: 2026-12-23, by the probes for VERDICTS-135 (its entry condition P2). In v0.2.92. Fixed the same day.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
Seen :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(all : ArrayList(&(i32, p))));
main :: (fn() -> unit)({
  n := i32(3);
  mut(s) := Seen(n)(all : ArrayList(&(i32, n)).new());
  s.all.push(&n);
});
export(main);
```

```text
error[E0909]: Cannot store `&(n)` into `ArrayList(&i32)` through the specialized slot `(&i32)`: the container's declared element origin is origin `p`, the value's origin is origin `n`, and a specialized container method's value slot takes a reference outside the container's declared origins only when the container checks its declared union (N2c).
```

The same field lent to a function that names its origin (`keep(&mut s.last, &n)` with `dst : &mut Option(&(i32, q))`) was E0923, "the origin `q` is fixed to `p` by `&mut s.last`". A parameter `s : &mut Seen(q)` and a method's `self.all.push(r)` were refused in the same way.

## Root cause

A struct's field types name their constructor's own origin parameters, and every instance shares them: `Seen(n)` is that struct with `n` as its type argument. `lend_through` (`src/evaluator/calls/function.yo`) reads the origins a `&mut` argument fixes from the argument's type. For the place `s.all` that was the field's type as declared, `ArrayList(&(i32, p))`, so the call was checked against `p`, which names nothing at the call.

## Fix

`_argument_origin_type` reads a field place from the type of the value it is a part of (`_field_place_type`, `place_part_type` in `src/evaluator/values/impl.yo`): the instance's arguments are put in for the constructor's parameters at every field step.

## Test

`tests/origins/unsound/declared-container-field-*.yo`.
