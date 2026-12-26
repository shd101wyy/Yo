# A negative impl of an imported type is not seen below its use

**Severity:** S1: a type is taken for `Send` although an `impl(P, !(Send))` says it is not, so a value may go to another thread, with no diagnostic.

**Status:** FIXED (v0.2.95). Released v0.2.94 has it.

## Reproducer

`b6.yo`:

```yo
P :: struct(v : i32);
make :: (fn() -> P)(P(v : i32(1)));
export(P, make);
```

`main.yo`:

```yo
{ println } :: import("std/fmt");
{ P, make } :: import("./b6.yo");
main :: (fn() -> unit)({
  println(Type.impls(P, Send));
  a := make();
  println(&a.v);
});
impl(P, !Send);
export(main);
```

It prints `true`, and a call with `where(T <: Send)` takes the value. With the `impl` above `main` it is `false`, and the call is E0602. v0.2.94 also answered `true` where `b6.yo` itself asks for `P <: Send`.

## Root cause

A module's pending impls were found by the type's name in the modules that declare the type. `main.yo` imports `P`, so its impl was passed over while `b6.yo` asked about `P`. The name was then removed from the set of types with a pending negative impl, and `main.yo`'s own question found none.

Finding it there would not be enough. `b6.yo`, or a third module, may have used `P <: Send` before `main.yo` is evaluated, and whether it has depends on the order of the imports.

## Fix

A negative impl stands in the module that declares the type, and so does a `Drop` impl, for the same reason; anywhere else it is E0641, at the impl (`_throw_if_outside_its_types_module`, `src/evaluator/values/impl.yo`; `plans/reference/TRAIT_COHERENCE.md`, rule 2). A pending impl that cannot be evaluated yet stays recorded (`_register_pending_answers`, `src/evaluator/context.yo`), which `Copy` impls in other modules still need.

Tests: `tests/cli-cases/check-negative-impl-of-an-imported-type`, `tests/negative-impl.test.yo`.
