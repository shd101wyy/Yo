# An `Impl(Iterator(Item := T))` result is not a `for` source, and its `next()` emits invalid C

**Severity:** S2 — a function may declare its result `Impl(Iterator(Item := i32))`, but `for` over the result is E0610, and stepping it by `.next()` passes `yo check` and fails in the C compiler; no wrong code reaches a binary. The workaround is a named result type or a `where(I <: Iterator(Item := T))` consumer.

- Filed: 2026-11-28, finding 1 of [`plans/backlog/GENERATORS.md`](../../plans/backlog/GENERATORS.md) §10 (VERDICTS-97 probes `p01` and `p01b`). A generator's value is this result type, so the bug blocks G-1. It is a general bug and is fixed whether or not generators are adopted.
- Status: FIXED 2026-12-05 on branch `v0285/g0d-impl-iterator` (GENERATORS G-0d), together with its sibling (one cause).
- No duplicate: no doc under `issues/` names `Impl(Iterator(`, and no file in `std/`, `src/`, `tests/` or `docs/` spells that result type, which is why it went unseen.

## Reproducer

Two files, each with the same `Evens` iterator and `evens :: (fn(n : i32) -> Impl(Iterator(Item := i32)))(Evens(i : i32(0), n : n));`:

- `issues/repros/2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c-for.yo`: `for(evens(i32(10)), v => { sum = (sum + v); })`. Expected output `for: 20`.
- `issues/repros/2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c-next.yo`: `mut(it) := evens(i32(6));` stepped by `it.next()` in a `while(true, match(...))`. Expected output `manual: 6`.

The control, VERDICTS-97 probe `p01c`, passes: the same iterator under a named result type `-> Evens`, consumed through `where(I <: Iterator(Item := i32))`, `map` and `take`, prints 20 and 9.

## Output

The v0.2.80 seed (`~/.local/bin/yo`, bundled std), 2026-11-28. The `for` file, `yo check`:

```text
error[E0610]: No method "into_iter" on Impl(Iterator): the type has no field or method with that name.
Receiver slot types probed: Impl(Iterator), &Impl(Iterator), &mut Impl(Iterator), &&Impl(Iterator).
   --> 2026-11-28-an-impl-iterator-result-is-not-a-for-source-and-its-next-emits-invalid-c-for.yo:27:3
   |
27 |   for(evens(i32(10)), v => {
   |   ^
help: run `yo explain E0610` for more information
yo: error: check: 1 file(s) failed evaluator coverage
```

The `next` file: `yo check` reports `evaluator OK`; `yo compile`:

```text
/tmp/genplan-out/a.out.c:2401:32: error: initializing '__yo_t_8199573317496628191' (aka 'struct __yo_t_8199573317496628191_struct') with an expression of incompatible type '__yo_t_14164386760141089438' (aka 'struct __yo_t_14164386760141089438_struct')
7 warnings and 1 error generated.
yo: error: compile: C compiler failed (exit 1) on /tmp/genplan-out/a.out.c
```

A stage 1 of `d5f2a339e` (develop `56933fcd8` plus one fix, run with this tree's std) gives the same E0610 and the same C error with other type hashes.

## Root cause (first pass)

- **`next`.** The call on the `Impl(Iterator(Item := i32))` binding is typed by the trait's member signature with the associated type left abstract. The temporary's C type is the struct the emitted C comments `//  : Option(Item)`, whose `Some` payload is a `void*` (`void* __yo_pat___yo_v_v = ….data.__yo_v_Some.__yo_v_value;`); the callee, `Evens.next`, returns the `Option(i32)` struct. The `Item := i32` binding of the `Impl(...)` wrapper (the reserved SomeT `Impl`, `src/types/definitions.yo`) is not substituted into the member's result type, or the hidden concrete type is not used to type the call.
- **`for`.** `for` desugars to `.into_iter()`, which every iterator gets from the prelude's blanket `impl(generic(I : Type), where(I <: Iterator), I, into_iter : …)` (`std/prelude.yo`, "Blanket methods"). The method probe on an `Impl(Iterator)` receiver finds the trait's own members but does not try a blanket impl whose `where` bound the wrapper's trait satisfies, so every blanket combinator (`map`, `take`, …) is missing on the result too.

The `Dyn` form has the same unsubstituted `Option(Item)` in its vtable thunk: `issues/fixed/2026-11-28-a-box-dyn-iterator-next-emits-invalid-c.md`.

## Cause and fix

The first pass was right on both counts, and a third gap showed once `for` resolved.

- **`next` (shared with the `Dyn` doc).** A receiver typed by a bound alone, an `Impl(...)` result or a `Dyn`, takes its methods from the bound trait's member list (`get_receiver_methods_of_bounds_from_env`, `src/env.yo`, the `SomeT` and `Dyn` walks). The member type there names the associated type by the trait's own variable (`next : fn(self : &mut Self) -> Option(Self.Item)`), and nothing applied the bound's spelled `Item := i32`, so the call was typed `Option(Item)`. Fixed by `trait_member_type_under_bindings` (`src/types/substitution.yo`): the member type with each associated-type variable the bound spells replaced by its binding (the trait body's variable of that label, at `Self`'s frame level). The three bound walks in `env.yo` type their entries through it.
- **`for` and the blanket adapters.** `try_match_generic_impl` (`src/evaluator/values/impl.yo`) returned "no match" for every receiver that stayed a `SomeT` after the env lookup. An opaque type (`is_bound_closure_identity`: an `Impl(...)` result or a closure's type, carrying its hidden concrete type) is no type parameter but a type of its own, so it is now matched as itself: `impl(generic(I), where(I <: Iterator), I, into_iter : ...)` takes `I :=` the opaque type, and its where clause is judged by the opaque type's bounds. Its hidden type's other impls and inherent methods stay out of reach (`it.peek_i()` on the result is still E0610).
- **The associated type a bound spells was never read.** `collect` on `IterMap(<the result>, ...)` and a consumer `fn(generic(I, A), it : &mut I, where(I <: Iterator(Item := A))) -> Option(A)` both need `A` from `I`'s bound. `type_implements_trait`'s `SomeT` arm (`src/evaluator/trait-checking.yo`) answered from the bound's trait id alone and bound nothing; `_check_associated_type_constraints` and `resolve_assoc_type_for_target` read only impls. A new `_bound_assoc_type` reads the binding off the target's own bound (or an env where clause), and all three use it: a spelled binding that disagrees with the query is no implementation, an agreeing one binds `A`, a label the bound leaves open is unjudged as before.

## Test

`tests/iterator-combinators.test.yo`, "an Impl(Iterator) result is a for source", "... steps by next with the bound's Item" and "... takes the blanket adapters and moves" (`for`, `next` typed `Option(i32)`, `map` + `collect`, a move then `sum`). Under the develop binary the three fail to compile (E0610, `into_iter`); they pass after the fix. Both reproducers print `for: 20` and `manual: 6`, also under ASan.
