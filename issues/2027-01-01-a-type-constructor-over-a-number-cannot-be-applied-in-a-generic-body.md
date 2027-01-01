# The body of a generic function cannot name a type by its own number parameter

**Severity:** S2: a valid program is refused.

**Status:** OPEN. Found 2027-01-01 by the prover's fourth reader, as `Buf(N).LAST`; the v0.2.100 branch does it.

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

Not examined. `N` has the type `Type` in the body, as a type parameter has; the signature reads the binder's own kind.
