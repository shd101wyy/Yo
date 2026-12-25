# A constructor that crosses the two origins of a holder is accepted

**Severity:** S1 — accepted, and AddressSanitizer reports a stack-use-after-scope.

**Status:** OPEN on develop and on the parked branch `v0292/deref-store-root` (checked 2026-12-24, `--optimize 0`: at `-O1` the program prints 8, the dead `y`, and AddressSanitizer is silent). For the loan-facts pass (v0.2.96).

**Found:** 2026-12-23, by the ruling on lane `deref-store-root` (VERDICTS-134 §0); the escape was then reproduced. The v0.2.91 seed and develop have it.

## Reproducer

`issues/repros/2026-12-23-a-constructor-that-crosses-the-two-origins-of-a-holder-is-accepted.yo`:

```yo
{ println } :: import("std/fmt");
S2 :: (fn(comptime(z) : Origin, comptime(w) : Origin) -> comptime(Type))(struct(r : &(i32, z), t : &(i32, w)));
_cross :: (fn(generic(p : Origin, q : Origin), a : &mut S2(p, q), s : &S2(p, q)) -> unit)({
  a.* = S2(p, q)(r : s.t, t : s.r);
});
main :: (fn() -> unit)({
  x := i32(7);
  mut(out) := &x;
  {
    y := i32(8);
    mut(a) := S2(x, y)(r : &x, t : &y);
    s := S2(x, y)(r : &x, t : &y);
    _cross(&mut a, &s);
    out = a.r;
  };
  println(`${out.*}`);
});
export(main);
```

## Cause

The value `S2(p, q)(r : s.t, t : s.r)` puts what is over `q` into the field over `p`. The store into `a` is checked by its flat root set (`_bind_join_subset_check`): `{p, q}` is inside `{p, q}`, whatever field each one is in. The caller then trusts the field's type: `a.r` holds `x` alone.

`a.r = s.t`, the same crossing by a field store, is E0923 on the parked branch only. A constructor call needs its result compared with its type position by position.
