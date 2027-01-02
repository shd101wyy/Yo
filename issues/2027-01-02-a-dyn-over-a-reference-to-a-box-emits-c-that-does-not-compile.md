# `dyn(&b)` of a `Box` by an impl for the `Box` itself emits C that does not compile

**Severity:** S3: a right program does not build; no wrong program runs.

Found 2027-01-02 on `v02100/dyn-entry-origins`. v0.2.99 does the same.

```yo
{ println } :: import("std/fmt");
Num :: trait(num : (fn(self : &Self) -> i32));
A :: struct(n : i32);
impl(A, Num(num : (self -> self.n)));
impl(generic(C : ?Sized), where(C <: Num), Box(C), Num(num : (fn(self : &Self) -> i32)(self.*.*.num() + i32(100))));
main :: (fn() -> unit)({
  b := Box.new(A(i32(1)));
  (d : &Dyn(Num)) = dyn(&b);
  println(`${d.num()}`);
});
export(main);
```

The C compiler refuses the wrapper in the vtable (names shortened, `T` is the type of the `Box`):

```text
error: passing 'T' (aka 'struct ...') to parameter of incompatible type
  return fn_yo_id_...((*(T*)self_ptr));
```

`num` takes a `&Self`, and `Self` is the `Box`, so it wants the pointer to it. The wrapper reads the value there instead, as it does for a member that takes `Self`. With a `Box(Dyn(Num))` over `Box.new(b)` the same program runs and prints 101.
