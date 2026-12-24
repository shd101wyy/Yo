# A value read at a type parameter is stored under a written origin

**Severity:** S1 — accepted, and AddressSanitizer reports a stack-use-after-scope.

**Status:** OPEN on develop (checked 2026-12-24 with a compiler that has #2723: accepted, and at `--optimize 0` AddressSanitizer reports the read). The parked branch `v0292/deref-store-root` refuses it; the loan-facts pass (`plans/backlog/LOAN_FACTS_PASS.md`, v0.2.96) replaces this checker and is to judge it.

**Found:** 2026-12-23, by lane `deref-store-root`. The v0.2.91 seed and develop have it for a by-value parameter, a `match` payload, an element and a capture.

## Reproducer

`issues/repros/param-origin-type-var-by-value.yo`:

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

VERDICTS-134: a value read through a parameter is never the empty set unless its type says that it holds nothing.
