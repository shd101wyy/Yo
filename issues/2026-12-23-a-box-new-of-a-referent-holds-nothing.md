# `Box.new(b.*)` holds nothing

**Severity:** S1 — accepted, and AddressSanitizer reports a stack-use-after-scope.

**Status:** OPEN on develop (checked 2026-12-24 with a compiler that has #2723: accepted, and AddressSanitizer reports the read). The parked branch `v0292/deref-store-root` refuses it; the loan-facts pass (`plans/backlog/LOAN_FACTS_PASS.md`, v0.2.96) replaces this checker and is to judge it.

**Found:** 2026-12-23, by lane `deref-store-root`. The v0.2.91 seed and develop have it. `Box.new(&b.*.*)` is E0923.

## Reproducer

`issues/repros/param-origin-box-new.yo`:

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
