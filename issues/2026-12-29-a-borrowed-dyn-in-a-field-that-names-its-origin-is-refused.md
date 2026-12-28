# A `&Dyn` of a value that borrows is refused in a field that names its origin

**Severity:** S2

`Hd(p)` has a field `d : &(Dyn(Src), p)`. `Hd(k)(d : dyn(&k))` is E0923 when `k` holds a borrow of `b`, with no later
write of `b`. The program is right, and v0.2.95 accepts it.

## Reproducer

```yo
{ String } :: import("std/string");
Src :: trait(give : (fn(self : &Self) -> usize));
K :: struct(c : &str);
impl(K, Src(give : (fn(self : &Self) -> usize)(self.c.len())));
Hd :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(d : &(Dyn(Src), p)));
main :: (fn() -> unit)({
  b := String.from("hello heap string");
  k := K(c : b.as_str());
  h := Hd(k)(d : dyn(&k));
  _n := h.d.give();
});
export(main);
```

```
error[E0923]: Cannot keep a value in `h` that holds a reference to `b`: its type is declared over `k`, and a holder
points only into the places its origin lists.
```

The loan-facts pass gives the error (rule N4); the tree checker accepts the program. With `struct(d : &(K, p))` in place
of the `&Dyn` both accept it.

## What to write instead

A field that names no origin, `struct(d : &Dyn(Src))`: the program is accepted, and the holder keeps `b` borrowed.

## Root cause

What stands under a `&Dyn` is held at the reference since
`issues/fixed/2026-12-29-a-borrowed-dyn-over-a-holder-is-judged-static.md`. In `Hd(p)` it is held at a position that names
no origin, beside the one for `p`. N4 judges the value by the names that the declared type lists, `k` alone. Where it
tells this position from the one that `K`'s own elided field has was not looked into.
