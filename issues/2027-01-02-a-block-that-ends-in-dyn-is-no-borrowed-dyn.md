# A block that ends in `dyn(&k.*)` is no `&Dyn`

**Severity:** S3 (a right program is refused at compile time)

A function with the result `&Dyn(Src)` may have `dyn(&k.*)` as its whole body. The same expression as the tail of a block, or in a `return`, is refused.

```yo
{ println } :: import("std/fmt");
Src :: trait(give : (fn(self : &Self) -> unit));
impl(i32, Src(give : (fn(self : &Self) -> unit)(println("n"))));
f :: (fn(k : &i32) -> &Dyn(Src))({
  dyn(&k.*)
});
main :: (fn() -> unit)({
  e := i32(1);
  f(&e).give();
});
export(main);
```

```
error: This function returns `&Dyn(Src)`, a projection: its result is a reference: a place of type `Dyn(Src)` written `&place`, or a reference binding (`x` for `x : &Dyn(Src)`), and this body has type `Dyn(Src)`.
```

With `return(dyn(&k.*))` it is E0605, `Expected type "*(Dyn(Src))", but got "Dyn(Src)"`.

**Cause:** to be confirmed. The expected type `&Dyn(Src)` seems to reach `dyn` as the body itself and not through a block or a `return`.
