# A `Dyn` that leaves an associated type unbound passes `check` and its vtable wrapper emits invalid C

**Severity:** S2 — `&mut Dyn(Iterator)` (no `Item := T`) or `&mut Dyn(Coroutine(i64))` (no `Yield`, `Return`) passes `yo check`, and the C compile fails in the wrapper of the member whose signature names the unbound associated type. No wrong code reaches a binary.

- Filed: 2026-12-15 by lane `v90-c2` (COROUTINES C-2). The coroutine face is VERDICTS-98's probe `p08b`, which COROUTINES.md §7 gives to C-2; [`issues/fixed/2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.md`](2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.md) fixed the bound form and left this one as "a separate question".
- Status: fixed in the same PR.

## Reproducer

`issues/repros/2026-12-15-a-dyn-that-leaves-an-associated-type-unbound-emits-invalid-c.yo`: `step :: (fn(c : &mut Dyn(Iterator)) -> bool)(match(c.next(), .Some(_) => true, .None => false))`, called with `dyn(&mut m)` of a `Count <: Iterator(Item := i32)`.

## Output

A stage 1 of `f06953731` (integ-v0289 20), with the tree std: `yo check` passes; `yo compile`:

```text
r.bin.c:1219:10: error: used type '__yo_t_14506246901446950444' (aka 'struct __yo_t_14506246901446950444_struct') where arithmetic or pointer type is required
 1219 |   return (__yo_t_14506246901446950444)yo_id_8687336978393788057000000(((__yo_t_11783583732749225903*)self_ptr));
yo: error: compile: C compiler failed (exit 1) on r.bin.c
```

`p08b` (`drive :: (fn(c : &mut Dyn(Coroutine(i64)), a : i64) -> bool)(match(c.resume(a), …))`) gives the same error in `resume`'s wrapper.

## Root cause

A `Dyn` erases its concrete type, and with it every associated type it does not bind: under `Dyn(Iterator)` the `Option(Self.Item)` that `next` returns is `Option(i32)` for one impl and `Option(bool)` for another, so the slot has no one C type. The vtable typedef and each impl's wrapper type the slot from the trait's member with `Item` left abstract, and the wrapper casts the impl's concrete `Option(i32)` struct to that abstract struct. The rule that keeps a member a `Dyn` cannot call out of the vtable, `dyn_member_unsafe_reason` (`src/types/utils.yo`: `Self` outside the receiver, `generic(...)` binders), looked at the member alone and never at the bindings of the trait the `Dyn` lists.

## Fix

`dyn_member_unsafe_reason` takes the listed trait as well as the member, and also rejects a member that names an associated type at `Self`'s level that the listed trait does not bind (`_member_unbound_assoc_type`). Every reader of the rule passes the trait: the vtable typedef (`src/codegen/types/generation.yo`), the wrappers (`src/codegen/functions/dyn.yo`), the slot readers (`src/types/utils.yo`), the slot names and the by-value receiver check (`src/evaluator/types/dyn.yo`, `src/evaluator/values/dyn.yo`), and the call check, which reports E0614:

```text
error[E0614]: Method "resume" cannot be called through a Dyn receiver (Dyn(Coroutine(i64))): its signature names the associated types Yield and Return, which the Dyn does not bind, so each impl gives them their own types.
help: bind them in the Dyn: write Dyn(Coroutine(i64)(Yield := …, Return := …))
```

The diagnostic names every unbound type the member uses, prints the receiver as written, and its help is only the binding; the trait needs no change (pinned by `tests/cli-cases/check-a-dyn-that-binds-no-yield-names-each-unbound-type`).

As for the other two reasons, forming the `Dyn` and calling its other methods is fine; the bound form (`Dyn(Iterator(Item := i32))`) is unchanged. `yo explain E0614` says so.

Tests: `tests/dyn.test.yo`, "a Dyn that leaves an associated type unbound calls only the methods that do not name it (E0614)" (a trait with one member that names `Item` and one that does not, the bound twin, and `Dyn(Iterator)`), and `tests/coroutines.test.yo`, "a Dyn(Coroutine(R)) that binds no Yield cannot resume (E0614)". Under the base binary the test's `comptime_expect_error(d.*.peek(), …)` finds no error and the batch fails to compile; after the fix the file's 78 tests pass.

A second cause showed while writing the test: `Dyn(_DynSrc)` and `Dyn(_DynSrc(Item := i32))` in one program were one type to the CTFE memo, because type compatibility judged only a binding both sides spell, so the bound `Dyn` took the unbound one's type and `e.*.peek()` was E0614. The two have different vtables (one has a `peek` slot), so the `Dyn` arm of `src/types/compatibility.yo` now also requires each pair of matched traits to bind the same associated types (`_dyn_traits_bind_same_labels`); the type key already told them apart.
