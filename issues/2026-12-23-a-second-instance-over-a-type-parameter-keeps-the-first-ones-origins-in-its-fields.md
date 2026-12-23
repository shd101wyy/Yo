# A second instance of a generic holder keeps the first one's origins in its fields

**Severity:** S2 — a right program is refused, and which program is refused depends on which instance was written first.

- Filed: 2026-12-23, found while fixing `issues/fixed/2026-12-23-a-container-field-of-a-declared-holder-refuses-the-holders-own-origin.md`. In v0.2.92 and on develop `839773d6e6`.

## Reproducer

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

The constructor memo compares types with origins erased, so `W(&(i32, m))` is served the struct made for `W(&(i32, n))`. `_restamp_instance_origins` (`src/evaluator/calls/comptime-fn.yo`) replaces its type arguments, not its field types. A field typed by an `Origin` parameter keeps that parameter's name and is read through the instance; a field typed by a type parameter was evaluated with `T` already bound, so it spells the first call's `n`, and nothing says which argument it came from.

## What a fix needs

The field types as the constructor writes them, with `T` still a variable, so that each instance can put its own arguments in. Renaming the first instance's origins to the second's by position is not enough: a first instance `P(&(i32, n), &(i32, n))` does not say which `n` belongs to which parameter.
