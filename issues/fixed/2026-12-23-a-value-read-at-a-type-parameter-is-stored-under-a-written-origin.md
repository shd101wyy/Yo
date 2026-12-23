# A value read at a type parameter is stored under a written origin

**Severity:** S1 — accepted, and AddressSanitizer reports a stack-use-after-scope.

**Found:** 2026-12-23, by lane `deref-store-root`. The v0.2.91 seed and develop have it for a by-value parameter, a `match` payload, an element and a capture.

## Reproducer

`tests/origins/unsound/param-origin-type-var-by-value.yo`:

```yo
{ println } :: import("std/fmt");
Bx :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
_put :: (fn(generic(A : Type, T : Type, p : Origin), a : &mut Option(&(T, p)), v : A, where(A <: Copy)) -> unit)({
  a.* = v;
});
main :: (fn() -> unit)({
  x := i32(7);
  mut(out) := Option(&i32).Some(&x);
  {
    y := i32(8);
    b := Option(&i32).Some(&y);
    _put(&mut out, b);
  };
  match(out, .Some(r) => println(`${r.*}`), .None => ());
});
export(main);
```

## Cause

The body is evaluated at `A := Option(&i32)`, so the types agree. `origin_of` gives a by-value parameter no root of its own, and its declared type writes no origin, so the value holds the empty set, which passes every check.

VERDICTS-134: a value read through a parameter is never the empty set unless its type says that it holds nothing. Rows: `tests/origins/unsound/param-origin-type-var-*.yo`.

## Fix

Fixed in v0.2.94 (`VERDICTS-134.unnamed-held-origin`): the value holds an origin without a name, and a place that spells its origins refuses it (E0923).
