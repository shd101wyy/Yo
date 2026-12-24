# A field of a second generic instance names the first one's origin

**Severity:** S1 — a reference to a dropped local is accepted and read; and a right program is refused. Which one happens depends on the instance the function wrote first.

- Filed and fixed: 2026-12-23. Found while fixing `issues/fixed/2026-12-23-a-container-field-of-a-declared-holder-refuses-the-holders-own-origin.md`. In v0.2.92 plus develop `6bf88a0432` (that build contains #2658, which fixed the constructor memo for results that are no type of their own; a `struct` is one, and is not covered).

## Accepted, and wrong

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
main :: (fn() -> unit)({
  n := ArrayList(i32).new();
  a := W(&(ArrayList(i32), n))(v : &n);
  mut(keep) := &n;
  {
    mut(m) := ArrayList(i32).new();
    m.push(i32(4));
    b := W(&(ArrayList(i32), m))(v : &m);
    keep = b.v;
  };
  println(&keep.len());
  println(&a.v.len());
});
export(main);
```

It prints `0` for `keep.len()`: `m`, which held one element, is dropped. Without the binding `a`, `keep = b.v` is E0911, as it should be.

## Refused, and right

```yo
{ ArrayList } :: import("std/collections/array-list");
W :: (fn(comptime(T) : Type) -> comptime(Type))(struct(all : ArrayList(T)));
main :: (fn() -> unit)({
  n := i32(3);
  m := i32(4);
  mut(a) := W(&(i32, n))(all : ArrayList(&(i32, n)).new());
  a.all.push(&n);
  mut(b) := W(&(i32, m))(all : ArrayList(&(i32, m)).new());
  b.all.push(&m);
});
export(main);
```

```text
error[E0923]: `&m` carries origin `m`, outside `n`: the origin `n` is fixed to `n` by `b.all`, and an origin reached through a `&mut` pointee or under an `UnsafeCell` is invariant: widening it would let that argument hold a reference past `m`'s scope.
```

Written `W(&i32)` twice, the program is accepted.

## Root cause

The constructor memo compares types with origins erased, so `W(&(i32, m))` is served the struct made for `W(&(i32, n))`. `_restamp_instance_origins` (`src/evaluator/calls/comptime-fn.yo`) replaces its type arguments, not its field types. A field typed by an `Origin` parameter keeps that parameter's name and is read through the instance. A field typed by a type parameter was evaluated with `T` already bound, so it spells the first call's `n`, and a read of the field takes that name for the place it holds.

Renaming the first instance's origins to the second's by position is not enough: a first instance `P(&(i32, n), &(i32, n))` does not say which `n` belongs to which parameter.

## Fix

A constructor's body sees a type argument whose origins are marks (`t_origin_of_argument` in `src/types/definitions.yo`): an elided origin that records which argument it stands for, and which of its origins. The shared struct's fields hold the marks, so they spell no call's names. Every reader takes a mark for an elided origin, and the readers of a field put in the origin of the instance's own argument:

- `place_part_type` (`src/evaluator/values/impl.yo`), for the type of a place lent to a call;
- `_pos_instance_sub` (`src/evaluator/utils.yo`), for the names a field read and a store through a parameter compare.

`nominal_has_hidden_origin` (`src/types/utils.yo`) does not count a mark: the origin is the argument's, which the type spells.

An `&` that the definition itself elides carries no mark, and is read as before: it may hold whatever the whole value holds. `static` is part of a type's identity, so it stays in the fields. A constructor that returns a type it does not declare (`Option(T)`) is evaluated with the arguments as written.

## Test

`tests/origins/unsound/instance-field-*.yo`. Before the fix, `-read`, `-nested`, `-tuple`, `-two-parameters`, `-two-functions` and `-store` were accepted, and `-store-pos` was refused.
