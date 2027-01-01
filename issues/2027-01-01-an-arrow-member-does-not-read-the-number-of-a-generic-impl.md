# A member written `self -> N` does not read the number of a generic impl

**Severity:** S2: a valid program is refused.

**Since:** v0.2.98 at the latest.

```yo
{ println } :: import("std/fmt");
Tr :: trait(t : (fn(self : &Self) -> usize));
impl(generic(N : usize), Array(i32, N), Tr(t : (self -> N)));
main :: (fn() -> unit)({
  y := [i32(1), i32(2)];
  println(`${y.t()}`);
});
export(main);
```

```text
error[E0604]: Function body has type `Type`, but the declared result type is `usize`.
```

With the signature written, `t : (fn(self : &Self) -> usize)(N)`, the program prints 2. In the short form the `N` of `generic(N : usize)` is still the type variable of that name.
