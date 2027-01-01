# A closure with an `Impl(...)` parameter of its own is an internal compiler error

**Severity:** S3: a program that `yo check` accepts ends in E1301 when it is compiled. Nothing wrong is compiled.

- Filed: 2027-01-02. It never worked: in v0.2.96 the C compiler refuses the program (a struct passed where the C of the closure takes `void *`).
- Component: `src/evaluator/values/anonymous-function.yo`, `src/evaluator/yir-build/build.yo` (`_open_reason`).

## Reproducer

```yo
{ println } :: import("std/fmt");
Src :: trait(give : (fn(self : &Self) -> unit));
P :: struct(n : i32);
impl(P, Src(give : (fn(self : &Self) -> unit)(println(&self.n))));
main :: (fn() -> unit)({
  k := P(n : i32(3));
  (g : Impl(Fn(k : &Impl(Src)) -> unit)) = (k => k.give());
  g(&k);
});
export(main);
```

```text
error[E1301]: internal compiler error: there is no C for the function closure_yo_id_…: unlowered: skipped: abstract trial
```

The same with the literal as the argument of a parameter `g : Impl(Fn(k : &Impl(Src)) -> unit)`.

## Root cause

A function with an `Impl(...)` parameter is evaluated again for each call, with the type the call gives. A closure's body is evaluated once, with the `Impl(...)` of its own parameter open, so it has no type to be compiled at.

## Fix

Refuse the slot with a code of its own: a closure is one function, so a parameter of it has one type (`&Dyn(Src)`, or the type's name). An instance for each call of a closure is the other way, a feature.

Related: `2026-12-28-a-generic-closure-literal-lent-to-an-impl-fn-parameter-is-invalid-c.md`.
