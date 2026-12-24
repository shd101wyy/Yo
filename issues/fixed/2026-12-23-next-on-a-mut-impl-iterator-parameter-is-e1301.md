# `x.next()` on an `&mut Impl(Iterator(...))` parameter is E1301

**Severity:** S1: an internal compiler error on valid input. `yo check` accepts it.

**Fixed:** 2026-12-23, v0.2.93.

Found 2026-12-23 by lane v92-default-instance-key, with the compiler of #2637 (develop `cce9d2756f` and the two instance keys).

## Reproducer

```yo
{ println } :: import("std/fmt");
n :: (fn(x : &mut Impl(Iterator(Item := usize))) -> usize)(x.next().unwrap_or(usize(0)));
f :: (fn(d : usize) -> Impl(Iterator(Item := usize)))(
  gen({ d }() => {
    yield(d);
  })
);
main :: (fn() -> unit)({
  mut(x) := f(usize(3));
  println(`${n(&mut x)}`);
});
export(main);
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

Expected: `3`. Reading the item where the generator is bound, `x.next()`, works.

## Root cause

`_evaluate_funcval_runtime_call` (`src/evaluator/calls/function.yo`) mints a specialization for a callee without type parameters only when every argument at an `Impl(Trait)` parameter has a concrete type. It asked whether the argument's type mentions any type variable. The opaque result of a function does: it is a type variable named `Impl` that carries its resolution, the generator's or the struct's type. So no specialization was minted, the callee stayed the abstract original, which codegen skips, and the call had nothing to call. `&mut` plays no part: by value and `&` failed the same way, with any trait. A `generic(I : Type)` parameter always specializes, and an argument whose type has a name is concrete, so both worked.

## Fix

The condition accepts a type whose type variables all resolve to concrete types (`type_somes_all_resolve_concrete`), as the condition for `comptime` type parameters beside it does.

## Test

`tests/opaque-impl-argument.test.yo`. `tests/generators.test.yo` takes its iterator as `Impl(Iterator)` again, and `tests/coroutines.test.yo` drives a coroutine through `&mut Impl(Coroutine(…))`.
