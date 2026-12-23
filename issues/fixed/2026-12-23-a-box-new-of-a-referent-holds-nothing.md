# `Box.new(b.*)` holds nothing

**Severity:** S1 — accepted, and AddressSanitizer reports a stack-use-after-scope.

**Found:** 2026-12-23, by lane `deref-store-root`. The v0.2.91 seed and develop have it. `Box.new(&b.*.*)` is E0923.

## Reproducer

`tests/origins/unsound/param-origin-box-new.yo`:

```yo
{ println } :: import("std/fmt");
_put :: (fn(generic(p : Origin, q : Origin), a : &mut Box(&(i32, p)), b : &mut&(i32, q)) -> unit)({
  a.* = Box.new(b.*);
});
main :: (fn() -> unit)({
  x := i32(7);
  mut(out) := Box.new(&x);
  {
    y := i32(8);
    mut(r) := &y;
    _put(&mut out, &mut r);
  };
  println(`${out.*.*}`);
});
export(main);
```

## Cause

`YO_DEBUG_ORIGIN=1` prints `[origin] (Box.new)((b.(*))) -> []`: the call's value holds nothing, so the store is not checked.

VERDICTS-134's wall refuses it. Rows: `tests/origins/unsound/param-origin-box-new{,-result,-lend}.yo`.

## Fix

Fixed in v0.2.94 (`VERDICTS-134.unnamed-held-origin`): the wall under `origin_of` accounts for every parameter that the value reads, so the store is E0923.
