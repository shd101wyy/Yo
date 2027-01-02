# `upcast` to a supertrait of the one trait of a `Dyn` emits C that does not compile

**Severity:** S2: a right program is accepted and then stops in the C compiler.

Found 2027-01-02 on `v02100/downcast-cell-origin`; v0.2.99 has it too.

```yo
{ println } :: import("std/fmt");
Tr :: trait(go : (fn(self : &Self) -> unit));
Up :: trait(more : (fn(self : &Self) -> unit), where(Self <: Tr));
E :: struct(n : i32);
impl(E, Tr(go : ((self) -> println(&self.n))));
impl(E, Up(more : ((self) -> ())));
main :: (fn() -> unit)({
  v := E(n : i32(1));
  (s : &Dyn(Up)) = dyn(&v);
  (t : &Dyn(Tr)) = upcast(s, Dyn(Tr));
  t.go();
});
export(main);
```

```text
error: no member named '__yo_up___yo_t_2024335971848663045' in 'struct __yo_t_5912213581523457691_vtable_s'
```

`docs/en-US/TRAIT_OBJECTS.md` says that the traits are compared after the supertraits are added, and the evaluator does so. The vtable of `Dyn(Up)` has no `__yo_up_<Tgt>` field for `Dyn(Tr)`. Not looked for further: the collection of the upcast targets is the place to start.
