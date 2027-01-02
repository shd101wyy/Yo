# The body of a generic function cannot name a type by its own number parameter

**Severity:** S2: a valid program is refused.

**Fixed:** v0.2.100, with `tests/argument-over-a-comptime-number.test.yo`.

**Found:** 2027-01-01 by the prover's fourth reader, as `Buf(N).LAST`.

## Reproducer

```yo
Buf :: (fn(comptime(N) : usize) -> comptime(Type))(struct(d : Array(u8, N)));
fits :: (fn(generic(N : usize), b : &Buf(N)) -> bool)(size_of(Buf(N)) >= b.d.len());
main :: (fn() -> unit)({
  b := Buf(usize(2))(d : [u8(1), u8(2)]);
  _ := fits(&b);
});
export(main);
```

```
error[E0601]: Cannot unify incompatible types:
Expected: "usize"
Given: "Type"
 --> fits.yo:2:67
```

The signature takes `Buf(N)`. In the body `Buf(N)` is refused wherever it stands: `size_of(Buf(N))`, `Buf(N).LAST` of a trait's constant, `X :: Buf(N);`.

**Workaround:** read what is needed from a value (`b.d.len()`), or make the type a parameter: `generic(B : Type), b : &B, where(B <: Caps)` and `B.LAST`.

## Cause

Not examined. `N` had the type `Type` in the body, as a type parameter has; the signature read the binder's own kind. Another change of v0.2.100 repaired it, and which one was not looked up. The test keeps it.
