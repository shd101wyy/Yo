# Two impls that take one trait default share its closure and generator bodies

**Severity:** S1: a silent wrong answer. A closure, generator or coroutine that a trait's `?=` default makes computes with another implementing type's `Self`, and a per-step clause of a default written as a `fn(...)` literal is never checked.

Found 2026-12-23 by lane v93-inherited-yields. Older than the two instance keys
([generators](2026-12-22-two-instances-of-a-generic-generator-function-share-one-body.md),
[closures](2026-12-22-a-closure-two-instances-of-a-generic-function-return-is-one-closure.md)), which did not cover it.

## Reproducer

```yo
{ println } :: import("std/fmt");
T :: trait(
  tag : (fn(self : &Self) -> i32),
  (sizes : (fn(self : &Self) -> (r : Impl(Iterator(Item := usize))))) ?= (
    self -> gen(() => {
      yield(size_of(Self));
    })
  ),
  (sizer : (fn(self : &Self) -> (r : Impl(Fn() -> usize)))) ?= (self -> (() => size_of(Self)))
);
A :: struct(a : u8);
B :: struct(b : u64);
impl(A, T(tag : (fn(self : &Self) -> i32)(i32(1))));
impl(B, T(tag : (fn(self : &Self) -> i32)(i32(2))));
ap :: (fn(f : &Impl(Fn() -> usize)) -> usize)(f());
main :: (fn() -> unit)({
  a := A(a : u8(1));
  b := B(b : u64(1));
  mut(x) := a.sizes();
  mut(y) := b.sizes();
  println(`${x.next().unwrap_or(usize(0))} ${y.next().unwrap_or(usize(0))}`);
  p := a.sizer();
  q := b.sizer();
  println(`${p()} ${q()} ${ap(&p)} ${ap(&q)}`);
});
export(main);
```

It printed `8 8` and `1 1 8 8`; `1 8` and `1 8 1 8` are right.

The same default with a clause, `ensures(yields(g, v => (v > d)))` and a body that yields `d`, ran to its end when it
was a `fn(...)` literal.

## What else a default makes, two implementing types each

| In the default's body | Before |
| --- | --- |
| `gen`, as a literal, an arrow, or after a statement | wrong |
| a closure the default returns | wrong |
| a closure lent to a call, or to `iter().map(…)` | wrong |
| another default that makes one of these, called through `self` | wrong |
| any of these through a bound `where(H <: T)` | wrong |
| no closure: `size_of(Self)`, a call of a generic function, `self.other()` | right |
| `io.async` | right |
| a static member, a default with a `generic(...)` binder | right |
| a default called through `Dyn(T)` | right |
| the same default taken by a generic `impl` | right |

## Root cause

A default is evaluated once more for every `impl` that takes it (`_materialize_default_body`,
`src/evaluator/values/impl.yo`), with `Self` bound. That is not a specialization, so `enclosing_instance`, which the
closure and generator keys hold, was `""`, as it is for the trait's own evaluation of the default. All of them had one
key, and the first evaluation, the trait's, has no per-step checks spliced in.

## Fix

The evaluation marks its context with the id of the copy (`EvalContext.default_copy`), and `enclosing_instance` names
the innermost of the copy and the specialization in progress.

Test: `tests/trait-default-instances.test.yo`, `tests/cli-cases/contracts-runtime-yields-on-a-generic-function`
(`default.yo`).
