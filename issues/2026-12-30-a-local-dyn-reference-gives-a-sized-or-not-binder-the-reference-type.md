# A local `&Dyn` gives a `?Sized` binder the reference's type, not the `Dyn`

**Severity:** S2. A generic function over `&T` gets another `T` for this one kind of reference: here a wrong size, 16 for 24.

```yo
{ println } :: import("std/fmt");
N :: trait(name : (fn(self : &Self) -> u8));
W :: struct(a : i64, b : i64, c : u8);
impl(W, N(name : ((self : &Self) -> self.c)));
sz :: (fn(generic(T : ?Sized), r : &T) -> usize)(size_of_val(r));
via :: (fn(d : &Dyn(N)) -> usize)(sz(d));
main :: (fn() -> unit)({
  w := W(a : i64(1), b : i64(2), c : u8(3));
  (d : &Dyn(N)) = dyn(&w);
  a := sz(d);
  println(&a);
  b := via(d);
  println(&b);
});
export(main);
```

It prints `16` and `24`; both should be `24`. Found on try/v98-b1 with the printer of lowered bodies; both printers say the same.

| Argument of `sz` | `T` | Size |
| --- | --- | --- |
| `d`, a local typed `&Dyn(N)` and bound to `dyn(&w)` | `&Dyn(N)` | 16, the reference |
| `d`, a parameter `d : &Dyn(N)` | `Dyn(N)` | 24 |
| `&b.*` of a `Box(Dyn(N))` | `Dyn(N)` | 24 |
| `r`, `s`, `h`, locals typed `&W`, `&[u16]`, `&str` | the pointee | the value's |

`size_of_val(d)` itself, with no function between, says 24.

## Root cause

Not traced. The types are read off the emitted C: the instance for `sz(d)` takes a pointer to the fat pointer, and its size is the constant
16. So the binder is solved before the local is read as the reference it holds, which happens for the other locals.
