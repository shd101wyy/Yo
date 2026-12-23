# A value of one type parameter is stored where another one is written

**Severity:** S1 — accepted, and AddressSanitizer reports a stack-use-after-scope.

**Found:** 2026-12-23, by lane `deref-store-root`. The v0.2.91 seed and develop have it.

## Reproducer

`issues/repros/2026-12-23-a-value-of-one-type-parameter-is-stored-where-another-one-is-written.yo`:

```yo
{ println } :: import("std/fmt");
Bx :: (fn(comptime(E) : Type) -> comptime(Type))(struct(v : E));
_put :: (fn(generic(E : Type, F : Type), a : &mut Bx(E), s : F, where(E <: Copy, F <: Copy)) -> unit)({
  a.v = s;
});
main :: (fn() -> unit)({
  x := i32(7);
  mut(out) := Bx(Option(&i32))(v : .Some(&x));
  {
    y := i32(8);
    b := Option(&i32).Some(&y);
    _put(&mut out, b);
  };
  match(out.v, .Some(r) => println(`${r.*}`), .None => ());
});
export(main);
```

## Cause

The body type-checks because `E` and `F` are one type at this call. Its origins are then the caller's to relate, and the caller relates two arguments by the type variables the definition writes (`lend_through`): `out` and `b` share none, so `out` does not join what `b` holds.

VERDICTS-134 §4 gives this to the caller: `lend_through` has to relate two parameters whose variables' instantiations share a part that hands an origin (`_type_shares_origin_part`).
