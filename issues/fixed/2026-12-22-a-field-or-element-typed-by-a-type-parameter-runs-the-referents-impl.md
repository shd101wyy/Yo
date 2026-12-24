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

VERDICTS-127 rule R: `Self` is what the specialization binds the parameter to, and every receiver is lent as written. Test: the shapes above and a `match` arm's bindings in `tests/impl-ref.test.yo`, each asserting `&Foo`'s impl.

What a specialization reads is a record of the body's own check: which receiver is typed by which parameter (`g_type_parameter_receivers`). Once a disagreement with the record was an error (E1301) and no longer a silent call of another impl, the language suite showed four ways the record was wrong. The record is newer than v0.2.92, and the errors came with rule R: no release has them.

| The record was wrong because | Seen as | Now |
| --- | --- | --- |
| a body is checked again when an abstract caller passes its own parameter (`HashMap._hash` at `Q := K`), and that check wrote over the body's own | `hash`, `compare` on a `&str` "above `K`" in a map looked up by `&str` | an instance writes a record only where there is none |
| the calls a template string lowers to all stand at its opening backtick, so `"".formatter()` and the `fmt` of each `${v}` shared one record | `formatter` on a `comptime_str` "above `T`" | the key has the method and the receiver's own position (`_type_parameter_site`) |
| a `&` match binds a payload that is a reference as that reference, one reference fewer than `q : &F` | `match(&x, .Some(q) => q.rd(), …)` at `F = &Foo` | `type_parameter_self_of` takes it as the `F` it is |
| the element of `xs : ArrayList(F)` was typed by another function's `F` | no record after `xs(i).clone()`, E0634 for `x.*` in a generator | `issues/fixed/2026-12-23-the-instance-cache-takes-two-type-variables-of-one-name-for-one-inside-a-reference-or-a-pointer.md` |
