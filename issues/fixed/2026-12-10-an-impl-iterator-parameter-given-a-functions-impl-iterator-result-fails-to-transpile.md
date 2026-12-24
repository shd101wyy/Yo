# An `Impl(Iterator)` parameter given a function's `Impl(Iterator)` result fails to transpile

**Severity:** S2 — a valid call is an internal compiler error (E1301); writing the parameter as `generic(I : Type)` with `where(I <: Iterator(Item := T))` works.

**Fixed:** 2026-12-23, v0.2.93, with `issues/fixed/2026-12-23-next-on-a-mut-impl-iterator-parameter-is-e1301.md`.

## Symptom

No generators; the v0.2.86 seed and the G-1b tree agree:

```yo ignore
_collect_i32 :: (fn(sink(it) : Impl(Iterator(Item := i32))) -> ArrayList(i32))({
  mut(out) := ArrayList(i32).new();
  for(it, v => {
    out.push(v);
  });
  out
});
mk :: (fn(sink(xs) : ArrayList(i32)) -> Impl(Iterator(Item := i32)))(xs.into_iter());
main :: (fn() -> unit)({
  xs := ArrayList(i32).from([i32(1), i32(2), i32(3)]);
  got := _collect_i32(mk(xs));
  println(got.len());
});
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

With `YO_DEBUG_SWALLOW=1`, `_collect_i32`'s body fails as it is
specialized for the argument:

```text
[swallow] error[E0609]: Pattern .Some needs an enum value to match against, but this position has type unit
  --> impl_ret.yo:5:3
  |
5 |   for(it, v => {
```

The same happens with `it.next()` in place of the `for`, and when the
result is bound to a local first (`m := mk(xs); _collect_i32(m)`). Passing
`xs.into_iter()` directly (a named iterator type) works, and so does the
generic spelling of the parameter.

## Root cause

`_evaluate_funcval_runtime_call` (`src/evaluator/calls/function.yo`) mints a specialization for a callee without type parameters only when every argument at an `Impl(Trait)` parameter has a concrete type. It asked whether the argument's type mentions any type variable. The opaque result of a function does: it is a type variable named `Impl` that carries its resolution, the generator's or the struct's type. So no specialization was minted, the callee stayed the abstract original, which codegen skips, and the call had nothing to call. `&mut` plays no part: by value and `&` failed the same way, with any trait. A `generic(I : Type)` parameter always specializes, and an argument whose type has a name is concrete, so both worked.

## Fix

The condition accepts a type whose type variables all resolve to concrete types (`type_somes_all_resolve_concrete`), as the condition for `comptime` type parameters beside it does.

## Test

`tests/opaque-impl-argument.test.yo`. `tests/generators.test.yo` takes its iterator as `Impl(Iterator)` again, and `tests/coroutines.test.yo` drives a coroutine through `&mut Impl(Coroutine(…))`.

## Also (2026-12-16, GENERATORS G-4)

This document also reported a direct `next()` on a function's struct-backed `Impl(Iterator)` result. That is another bug, and it is open: `issues/fixed/2026-12-23-a-method-on-an-opaque-value-whose-type-has-a-generic-impl-is-e1301.md`.
