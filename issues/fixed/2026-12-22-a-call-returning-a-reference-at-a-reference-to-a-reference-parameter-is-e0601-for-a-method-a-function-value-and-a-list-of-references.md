# A call returning a reference, lent to a `&(&T)` parameter, is E0601 for a method, a function value, a `recur`, and an element of a list of references

**Fixed** 2026-12-23 (v0.2.93).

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

The read rule (`reference_read_wanted`, `src/evaluator/utils.yo`; `_projection_result_as_reference`, `src/evaluator/exprs/dispatch.yo`) makes a projection call the reference it returns where the expected type is a reference.

1. `check_if_function_parameter_matches_argument` (`src/evaluator/calls/helper.yo`) evaluated every argument of a slot over a reference with no expected type, so a call kept the type of the place it names. The named-function path (`src/evaluator/calls/function.yo`) passes the slot's pointee. Methods, `Dyn` methods, function and closure values and `recur` all take the first path.
2. Where the pointee was passed, a projection call's return type was matched against that pointee with one reference taken off (Step 10 of `try_to_call_function_with_arguments`), and the rule then wrapped the call. Neither asked whether the place the call names already has the expected type.

## Fix

An operand other than a name or a field access is evaluated for the slot's pointee on both paths, and an argument at such a slot is marked (`note_reference_slot_lend`): a call naming a place of the pointee's type matches it whole and lends that place. A block over such a call (`&{ xs.index(i) }`) yields a value, so it still needs `.*`.

## Tests

`tests/ref-of-ref.test.yo`: "a call returning a reference, at a & &T parameter of a method, a value and recur", "an element of a list of references, lent to a & &T slot by its projection", and two rows in "a call returning a reference, lent across an await".
