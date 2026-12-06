# `Box(Dyn(Iterator(Item := T)))` passes `yo check` and its `next` thunk emits invalid C

**Severity:** S2 — an erased iterator `Box(Dyn(Iterator(Item := i32)))` built with `dyn(Box.new(...))` passes `yo check`, and the C compile fails in the `Dyn` wrapper for `next`; no wrong code reaches a binary. There is no workaround that keeps the erasure.

- Filed: 2026-11-28, finding 2 of [`plans/backlog/GENERATORS.md`](../../plans/backlog/GENERATORS.md) §10 (VERDICTS-97 probe `p01d`). The erased form is how a recursive or stored generator is held, so the bug blocks G-2. It is a general bug and is fixed whether or not generators are adopted.
- Status: FIXED 2026-12-05 on branch `v0285/g0d-impl-iterator` (GENERATORS G-0d), together with its sibling (one cause).
- No duplicate: no doc under `issues/` names `Dyn(Iterator(`, and no file in `std/`, `src/`, `tests/` or `docs/` spells it.

## Reproducer

`issues/repros/2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.yo`: an `Evens` iterator boxed as `(mut(boxed) : Box(Dyn(Iterator(Item := i32)))) = dyn(Box.new(Evens(i : i32(0), n : i32(10))));` and stepped by `boxed.next()`. Expected output `boxed: 20`.

## Output

The v0.2.80 seed (`~/.local/bin/yo`, bundled std), 2026-11-28: `yo check` reports `evaluator OK`; `yo compile`:

```text
/tmp/genplan-out/a.out.c:1277:10: error: used type '__yo_t_8199573317496628191' (aka 'struct __yo_t_8199573317496628191_struct') where arithmetic or pointer type is required
9 warnings and 1 error generated.
yo: error: compile: C compiler failed (exit 1) on /tmp/genplan-out/a.out.c
```

A stage 1 of `d5f2a339e` (develop `56933fcd8` plus one fix, run with this tree's std) gives the same error with another type hash.

The failing line is the `Dyn` wrapper the codegen writes for `next`:

```c
static __yo_t_8199573317496628191 __yo_wrap___yo_t_9240772080484642047___yo_t_5858210373496575943_P___yo_v_next(void* self_ptr) {
  return (__yo_t_8199573317496628191)yo_id_2691851600975676037000000(((__yo_t_9240772080484642047*)self_ptr));
}
```

`__yo_t_8199573317496628191` is the struct the C comments `//  : Option(Item)`; the impl's `next` returns the `Option(i32)` struct, and C cannot cast one struct to another.

## Root cause (first pass)

The vtable slot for `next` is typed from the trait's member signature with the associated type `Item` left abstract: the `Item := i32` binding of `Dyn(Iterator(Item := i32))` is not substituted into the slot's result type. The wrapper then casts the concrete result to the abstract `Option(Item)` struct. The same unsubstituted `Option(Item)` types `next` on an `Impl(Iterator(Item := i32))` result: `issues/fixed/2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c.md`. A trait with an associated type that appears in a member's result, behind a `Dyn` with the binding spelled, is the general shape.

## Cause and fix

The first pass was right, and two more places carried the abstract `Item`:

- **The call's type.** `boxed.*.next()` took `next` from the `Dyn` walk of `get_receiver_methods_of_bounds_from_env` (`src/env.yo`) with the trait's own member type, `-> Option(Self.Item)`. It now goes through `trait_member_type_under_bindings` (`src/types/substitution.yo`), shared with the `Impl` doc: the bound's `Item := i32` replaces the trait's `Item` variable, so the call is `Option(i32)`.
- **The vtable.** The vtable typedef (`generate_dyn_declaration`, `src/codegen/types/generation.yo`) and each impl's wrapper (`src/codegen/functions/dyn.yo`, the slot type the wrapper is defined with) read the member type from the `Dyn`'s trait the same raw way; both now apply the bindings, so the slot returns `Option(i32)` and the wrapper needs no struct cast.
- **One `Dyn` per binding.** Two `Dyn`s that differ only in a binding were one type: `type_key` keyed a `Dyn` by its trait ids, and type compatibility compared a trait by id, so the CTFE memo handed `Dyn(Iterator(Item := bool))` the earlier `Dyn(Iterator(Item := i32))`, and the coercion of a `bool` iterator failed with `error: Type _DynFlags does not implement the trait Iterator required by Dyn(Iterator).` (found while writing the test; the same cause, so filed here). The `Dyn` key now carries each trait's spelled bindings (`src/types/type-key.yo`), and two traits whose bindings for one label differ are different (`src/types/compatibility.yo`).

`&mut Dyn(Coroutine(i64))` with no bindings spelled (COROUTINES probe `p08b`) still emits the struct cast: with nothing spelled the slot has no type to give `Yield`. That is a separate question (a `Dyn` of a trait with an unbound associated type in a member signature), not this bug.

## Test

`tests/dyn.test.yo`, "a Box(Dyn(Iterator(Item := T))) steps by next, one vtable per Item": an `i32` iterator and a `bool` iterator behind two `Box(Dyn(Iterator(Item := ...)))`, each stepped by `.*.next()`. Under the develop binary it fails to compile (the `_DynFlags` error above); it passes after the fix. The reproducer prints `boxed: 20`, also under ASan. `for` over the box waits for `Box(I) <: Iterator` (G-2).
