# A field or element typed by a type parameter runs the referent's impl

**Severity:** S1 — a valid generic body calls the wrong impl with no diagnostic: `(&self.v).rd()` or `xs(i).rd()` with an element type `T`, `T <: Rd`, at `T = &Foo` runs `Foo`'s `rd`, where the bound's impl is `&Foo`'s.

Found 2026-12-22 by lane `v92-v122q2`. The v0.2.91 seed does the same, and also for `self.v.rd()`, a nested field, a tuple element and a call result `mkf(v).rd()`. The receivers that are a binding or a match payload are `issues/fixed/2026-12-17-a-receiver-typed-by-a-type-parameter-is-probed-through-its-instantiation.md`; the lane's branch fixes those, and waits for a ruling on these.

## Reproducer

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
derive(Foo, Clone);
Rd :: trait(rd : (fn(self : &Self) -> i32));
impl(Foo, Rd(rd : (fn(self : &Self) -> i32)(self.n)));
impl(&Foo, Rd(rd : (fn(self : &Self) -> i32)(self.*.*.n + i32(100))));
Hold :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), where(T <: Rd), Hold(T), go : (fn(self : &Self) -> i32)((&self.v).rd()));
main :: (fn() -> unit)({
  a := Foo(n : i32(1));
  h := Hold(&Foo)(v : &a);
  println(`ref ${h.go().to_string()} want 101`);
  h2 := Hold(Foo)(v : a.clone());
  println(`val ${h2.go().to_string()} want 1`);
});
export(main);
```

`yo compile` succeeds and the program prints:

```text
ref 1 want 101
val 1 want 1
```

These print 101: `(T <: Rd).rd(&self.v)`, and `r := &self.v; r.rd()`.

## Root cause

Read from the source, not traced, for `(&self.v)`: `_receiver_own_reference_type` (`src/evaluator/calls/function.yo`) gives an explicit receiver the type `&` over the operand's READ type. The read of a field that holds a reference is already its referent, so at `T = &Foo` the own type is `&Foo` instead of `&&Foo`. The body's check recorded one reference above `T`, and `_type_parameter_self` takes it off and gets `Foo`. The `xs(i)` form was not traced.

## Fix

In progress on `integ/v0292-v122q2`, waiting for a ruling that amends VERDICTS-49 gap 3 (which receivers lend their own storage at a `&&U` slot). Test: the shapes above in `tests/impl-ref.test.yo`, each asserting `&Foo`'s impl.
