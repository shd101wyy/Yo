# A `Dyn` over a lent `Impl(...)` value passes `check` and its vtable names wrappers that are never emitted

**Severity:** S2 — `dyn(&mut g)` of a local typed by an `Impl(Iterator(…))` or `Impl(Coroutine(R)(…))` result (a `gen` or `coro` value, or any function's opaque result) at a `&mut Dyn(…)` slot passes `yo check`, and the C compile fails: the vtable's initializer names `__yo_wrap_…_next` (or `_resume`), which no code defines. No wrong code reaches a binary. The owned erasure, `dyn(Box.new(g))`, and a lent concrete struct work.

- Filed: 2026-12-15 by lane `v90-c2` (COROUTINES C-2), whose gate is that the `Dyn` rows run: the borrowed erased coroutine `&mut Dyn(Coroutine(i64)(Yield := i64, Return := i64))` failed this way when lent a `coro` value.
- Status: fixed in the same PR.

## Reproducer

`issues/repros/2026-12-15-a-dyn-over-a-lent-impl-value-emits-a-vtable-without-its-wrappers.yo`: `mut(g) := nums();` with `nums :: (fn() -> Impl(Iterator(Item := i32)))(gen(…))`, stepped by `step(dyn(&mut g))` where `step :: (fn(it : &mut Dyn(Iterator(Item := i32))) -> i32)(…)`. Expected output `1`, then `2`.

## Output

A stage 1 of `3dcfa9b51` (this lane's branch; the base `f06953731` gives the same), with the tree std: `yo check` passes; `yo compile`:

```text
refdyn_gen.bin.c:1373:18: error: use of undeclared identifier '__yo_wrap___yo_t_17210800357142384599___yo_t_602188563852532869_P___yo_v_next'
refdyn_gen.bin.c:1373:18: error: incompatible function pointer types initializing '__yo_t_10602053938017755544 (*)(void *)' (aka 'struct __yo_t_…') with an expression of type 'void (void *)'
```

`dyn(&mut b.*)` with `b := Box.new(nums())` runs: the box's payload type is the generator's own.

## Root cause

`_evaluate_dyn_over_lend` (`src/evaluator/values/dyn.yo`) resolves the `Dyn`'s trait values, the impl methods its vtable slots call, on the lent place's type through `_resolve_dyn_trait_values`, which looks the methods up by that type's id (`get_type_trait_methods_for_type`). A local bound from an `Impl(...)` result has the opaque value type (`is_opaque_value_type`: a `SomeT` whose resolution is the hidden concrete type), and the impls are registered on the hidden type, so every slot's value was empty. The wrapper pass (`generate_dyn_wrapper_functions`, `src/codegen/functions/dyn.yo`) emits a wrapper only for a slot with a value, while the vtable initializer lists every slot the trait has: the initializer named wrappers that were never written. The owned path reaches the box's payload type, which `Box.new`'s specialization had already resolved to the concrete type.

## Fix

`_resolve_dyn_trait_values` looks the impl methods up on the hidden concrete type when the payload is an opaque value type (`resolve_cell_chain`), as codegen already keys the instance on it (`resolve_some_type_to_concrete` in `_generate_dyn_over_lend`).

Tests: `tests/generators.test.yo`, "a generator lent as a Dyn(Iterator) is stepped through its vtable", and `tests/coroutines.test.yo`, "Box(Dyn(Coroutine(R)(...))) holds two coroutine types at one slot" (its `dyn(&mut c)` of a `coro` value). Both fail to compile their batch before the fix.
