# A store of a reference parameter into a generic struct's field spelled with that parameter's origin is E0923

**Severity:** S2 — a valid program is rejected, and the message contradicts itself (the value holds the origin of
`v`, and the holder points into origin `v`). Workarounds: build the holder with the reference, or name the origin.

Filed 2026-12-22, found while re-running the reproducers of the v0.2.91 generic value slot. Seen on v0.2.91 and on
develop at `1ed05e758f`.

## Reproducer

```yo
{ String } :: import("std/string");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(x : T));
f :: (fn(v : &String, ensures(true)) -> unit)({
  mut(h) := H(&(String, v))(x : v);
  h.x = v;
  _ := h.x.len();
});
main :: (fn(ensures(true)) -> unit)({
  k := String.from("a");
  f(&k);
});
export(main);
```

`yo check`, verbatim:

```
error[E0923]: Cannot store `v` through `h`: the value holds the origin of `v`, and `h` points only into origin `v`; each elided `&` in a parameter type is its own origin, which nothing relates to the others, so the stored reference could outlive what it points into.
  --> tmp/e0923/a.yo:5:9
  |
5 |   h.x = v;
  |         ^
help: declare one origin for both, `generic(p : Origin), v : &(String, p)`, or store an owned value
```

(The reproducer's `ensures(true)` draws a second, unrelated coverage error for a trivial clause.)

## What is accepted, same binaries

- The constructor on the line above, which stores the same `v` in the same field.
- A reference local of the same spelled type in place of the store: `(r : &(String, v)) = v;`.
- The named origin: `generic(p : Origin), v : &(String, p)` and `H(&(String, p))`.

## Root cause

Not traced. The constructor and the store disagree about the same value and the same slot, so the check of an
assignment through a field (the E0923 store path) reads one of the two origins differently from the argument check.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-store-of-a-reference-parameter-into-a-generic-field-of-its-own-origin-is-e0923.yo` (`scripts/origins-unsound.sh`).
