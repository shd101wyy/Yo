# `downcast(k.d, V)` of a field is E1301

**Severity:** S2: a right program is refused with an internal error. It is not accepted wrongly.

Found 2027-01-02 on `v02100/downcast-cell-origin`; v0.2.99 has it too.

```yo
{ println } :: import("std/fmt");
Tr :: trait(go : (fn(self : &Self) -> unit));
E :: struct(n : i32);
impl(E, Tr(go : ((self) -> println(&self.n))));
H :: struct(d : &Dyn(Tr));
main :: (fn() -> unit)({
  v := E(n : i32(1));
  k := H(d : dyn(&v));
  match(downcast(k.d, E), .Some(h) => println(&h.n), .None => ());
});
export(main);
```

```text
error[E1301]: internal compiler error: the borrow checker has no verdict on `main` (unlowered: downcast)
```

`(d : &Dyn(Tr)) = k.d; downcast(d, E)` works. The builder of YIR lowers a `downcast` of a variable and of a place behind a `Box`, not of a field that holds the reference.
