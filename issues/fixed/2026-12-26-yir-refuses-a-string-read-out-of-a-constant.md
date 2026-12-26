# YIR refuses a string read out of a constant

**Severity:** S3 — a body has no lowered form: under `YO_YIR=all` a compile of a program that passes a string field of a `::` constant, or calls a method on it, ends with a fault. Without the knob nothing changes.

**Status:** fixed (v0.2.95, YIR families-20). Found by `tests/internal/yir-build-calls.test.yo` in the gate of families-20. The build aee6513d3e accepted the program; fe727ed920 refused it.

## Reproducer

```yo
Named :: struct(name : &(str, static), n : i32);
NAMED :: Named(name : "fg", n : i32(1));
PAIR :: ("de", i32(1));
size :: (fn(s : &str) -> usize)(usize(1));
argument :: (fn() -> usize)(size(PAIR.0));
receiver :: (fn() -> usize)(NAMED.name.len());
main :: (fn() -> unit)({
  _a := argument();
  _b := receiver();
});
export(main);
```

`YO_YIR=dump yo check main.yo`, a line for each of the two bodies, such as:

```
[yir] fault place-type: body main.yo:5:29#183020: the place, a local of type `&Tuple(0 : &str, 1 : i32)`, has type `&str` and the node `str` at main.yo:5:38
```

## Root cause

A part of a constant is lent as a place in the constant's one object (`static_lend`, `src/evaluator/yir-build/places.yo`). The node of a field that is a reference has the type of what it refers to, so `PAIR.0` is a `str` while the place `(*t).0` is a `&str`: the place is one `&` short, and `check_place_type` refuses it. What such a node names is not in the constant's object at all, the reference in it is already the address.

## Fix

A `str` has no size, so a part of that type is never in the constant's object: `static_lend` answers `.None` for it, and the argument is the text the reference refers to, `static "de"`. Test: the bodies `part`, `field`, `element` and `receiver` of the program `constants` in `tests/internal/yir-build-calls.test.yo`, golden `tests/yir/dump/calls/constants.yir`.

A field that is a reference to anything else (`HOLD.r` with `r : &(i32, static)`) is still refused with the same fault. Its address is that of the constant it refers to (`tests/constant-object-identity.test.yo`), and the builder has no record of which constant that is. To lower it as an object of its own would be wrong without a word; `v0295/const-data` brings the record.
