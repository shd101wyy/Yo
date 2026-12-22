# A call returning a reference, lent to a `&(&T)` parameter, is E0601 for a method, a function value, a `recur`, and an element of a list of references

**Severity:** S2 — a valid program is rejected, with a message that names the wrong types; a local (`r := mkf(&a); h.tk(&r)`) works.

Found 2026-12-22 by lane `v92-reflend-spill`, on v0.2.91.

## Reproducer

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
Foo :: struct(n : i32);
H :: struct(k : i32);
mkf :: (fn(f : &Foo) -> &Foo)(f);
rd2 :: (fn(x : &(&Foo)) -> i32)(x.*.n);
impl(H, tk : (fn(self : &Self, x : &(&Foo)) -> i32)(self.k + x.*.n));
main :: (fn() -> unit)({
  a := Foo(n : i32(41));
  h := H(k : i32(1));
  _n := h.tk(&mkf(&a)); // 1
  mut(xs) := ArrayList(&Foo).new();
  xs.push(&a);
  _m := rd2(&xs.index(usize(0))); // 2
});
export(main);
```

Each of the two lines alone:

```text
error[E0601]: Cannot unify incompatible types: "&Foo" and "Foo"
```

## Two faces

1. **The call is left typed as its place.** `rd2(&mkf(&a))` on a named function is accepted. The same argument is E0601 for a method (an inherent one, a trait's, a generic type's), a `Dyn` method, a function value `f : (fn(x : &(&Foo)) -> i32)`, a closure value `f : &Impl(Fn(x : &(&Foo)) -> i32)`, and `recur`. A block `h.tk(&{ mkf(&a) })` is E0901 (it reads the referent by value). `h.tk(&r)` is accepted.
2. **The call is typed one reference too many.** `&xs.index(usize(0))` over `ArrayList(&Foo)` names a place of type `&Foo`, which is what the slot lends. It is E0601, bare too, while `&xs(usize(0))`, `&xs.index(usize(0)).*` and the generic slot `x : &T` are accepted and read the element.

## Root cause

Read, not traced. The read rule (`reference_read_wanted`, `src/evaluator/utils.yo`; `_projection_result_as_reference`, `src/evaluator/exprs/dispatch.yo`) makes a projection call the reference it returns where the expected type is a reference. Face 1: those call paths evaluate the argument without the slot's pointee as the expected type, so the call keeps its place's type `Foo`. Face 2: the expected type `&Foo` is a reference, so the call becomes `&(&Foo)` although its place already has the expected type; the rule does not compare the two.

The lowering of a call lent as the reference it returns (`lent_operand`, `src/codegen/exprs/other-fn-call.yo`) runs for each of these call forms, but only the named, trait-qualified and async calls reach it today, so a fix here needs run-time tests for the others.
