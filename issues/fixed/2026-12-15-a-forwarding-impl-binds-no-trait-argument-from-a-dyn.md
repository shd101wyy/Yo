# A forwarding impl binds no trait argument from a `Dyn`: `Box(C) <: Feed(R)` never matches at `C := Dyn(Feed(i64)(…))`

**Severity:** S2 — a correct forwarding impl over a parameterized trait never applies to a box of a `Dyn`, so the erased form of such a trait cannot be resumed, fed or passed to a bound through the box. A valid program is rejected (E0623, E0602); no wrong code is emitted. It blocked COROUTINES.md C-2's `Box(Dyn(Coroutine(R)(Yield := Y, Return := T)))`.

- Filed: 2026-12-15 by lane `v90-c2` (COROUTINES C-2), while adding the prelude's `Box(C) <: Coroutine(R)`: `b.resume(x)` on a `Box(Mean)` worked and on a `Box(Dyn(Coroutine(i64)(Yield := i64, Return := i64)))` was E0623.
- Status: fixed in the same PR.
- The sibling of [`issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md`](2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md), whose fix covered a concrete or generically implemented subject, and of [`issues/fixed/2026-12-11-a-dyn-binds-no-binder-through-its-associated-type.md`](2026-12-11-a-dyn-binds-no-binder-through-its-associated-type.md), which covered a trait with no parameter (`Box(I) <: Iterator`).

## Reproducer

`issues/repros/2026-12-15-a-forwarding-impl-binds-no-trait-argument-from-a-dyn.yo`: a user trait `Feed(R)` with an associated type `Out`, a concrete `Doubler <: Feed(i64)`, and the forwarding impl

```yo ignore
impl(
  generic(C : ?Sized, R : Type, O : Type),
  where(C <: Feed(R)(Out := O)),
  Box(C),
  Feed(R)(
    Out : O,
    feed : (fn(self : &mut Self, arg : R) -> O)(self.*.*.feed(arg))
  )
);
```

`b.feed(i64(2))` and `drive(&mut b)` on `(mut(b) : Box(Dyn(Feed(i64)(Out := i64)))) = dyn(Box.new(Doubler(n : i64(0))))`. Expected output `4` and `10`.

## Output

A stage 1 of `f06953731` (integ-v0289 20), with the tree std:

```text
error[E0623]: `b` has type `Box(Dyn((Out : Type, feed : fn(self : &mut Self, arg : i64) -> Out)))`, which has no member "feed"; its payload `Dyn((Out : Type, feed : fn(self : &mut Self, arg : i64) -> Out))` has one. `.` does not read through a handle.
  --> issues/repros/2026-12-15-a-forwarding-impl-binds-no-trait-argument-from-a-dyn.yo:34:16
```

Without the method call, the bound:

```text
error[E0602]: Type Box(Dyn((Out : Type, feed : fn(self : &mut Self, arg : i64) -> Out))) does not implement required trait (Out : Type, feed : fn(self : &mut Self, arg : i64) -> Out).
```

The same impl at `Box(Doubler)` matches.

## Root cause

`try_match_generic_impl` (`src/evaluator/values/impl.yo`) binds `C := Dyn(…)` from the receiver pattern. `R` and `O` occur only in the where clause `C <: Feed(R)(Out := O)`, which the where pass cannot discharge for a `Dyn`: `type_implements_trait`'s `Dyn` step matches a listed trait by id, and `Feed(i64)` and the clause's `Feed(R)` are two mints of one constructor with different ids. The binders then fall to the fourth recovery, `_bind_forall_from_trait_args`, and three pieces of it did not know a `Dyn`:

1. `_trait_instances_of`, the instances of the clause's trait the subject implements, read only the concrete and generic impl registries. A `Dyn` implements the traits it lists, as applied there, and is in neither registry, so no instance bound `R`.
2. `_bind_var_in_traits` read the two instances member by member only. `O` occurs in no member: it is the clause's `Out := O` binding, which only the listed instance's own binding `Out := i64` can bind.
3. `_param_clause_holds`, which checks the clause once `R` and `O` are read off it (`_trait_arg_clauses_hold`), also read only the impl registries, so a `Dyn` never held the clause it lists.

## Fix

In `src/evaluator/values/impl.yo`:

- `_trait_instances_of` answers a `Dyn` with each listed trait of the clause's base key.
- `_bind_var_in_traits` reads the associated-type bindings both instances spell, label by label, after the members.
- `_param_clause_holds` holds for a `Dyn` that lists an instance whose members agree with the clause's and that binds each associated type the clause binds, under the binders' substitution, to the same type (`_dyn_lists_trait_instance`). A `Dyn(Feed(bool)(Out := bool))` is no `Feed(i64)`.

Tests: `tests/impl.test.yo`, "a forwarding impl binds the trait argument a Dyn lists" (the method call, the bound, a box of the concrete type, and the predicate both ways), and `tests/coroutines.test.yo`'s C-2 tests through the prelude's `Box(C) <: Coroutine(R)`. The reproducer prints `4` and `10`.
