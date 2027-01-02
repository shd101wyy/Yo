# An impl over the trait's own argument, behind a `Dyn`, emits C without the member's wrapper

**Severity:** S2: a right program is accepted and then stops in the C compiler.

Found 2027-01-02 on `v02100/downcast-cell-origin`; v0.2.99 has it too.

```yo
{ println } :: import("std/fmt");
P1 :: (fn(comptime(A) : Type) -> comptime(Trait))(trait(put : (fn(self : &Self, a : &mut A, b : A) -> unit)));
Cp :: struct(z : i32);
impl(
  generic(T : Type),
  Cp,
  P1(T)(
    put : (
      (self, a, b) -> {
        a.* = b;
      }
    )
  )
);
p2 :: (fn(s : &Dyn(P1(i32)), a : &mut i32) -> unit)(s.put(a, i32(7)));
main :: (fn() -> unit)({
  c := Cp(z : i32(1));
  mut(o) := i32(1);
  p2(dyn(&c), &mut o);
  println(&o);
});
export(main);
```

```text
error: use of undeclared identifier '__yo_wrap___yo_t_3562837182729407207___yo_t_6813782103943480764_P___yo_v_put'
```

The type variable `T` of the impl stands only in the trait's argument (`impl(generic(T : Type), Cp, P1(T)(...))`), not in the type that the impl is for. The member of the instance is not specialized, so the vtable names a wrapper that is never written.
