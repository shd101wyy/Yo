# A generic impl never matches when the receiver does not bind a trait argument: `impl(generic(C, R), where(C <: Feed(R)), Wrap(C), Feed(R)(…))` is E0602 / E0610

**Severity:** S2 — a correct forwarding impl over a parameterized trait never applies, so no wrapper (`Box(C)`, a user struct) can forward a parameterized trait. It blocks COROUTINES.md C-2's `Box(C) <: Coroutine(R)` prelude impl (audit #2215 finding 5); the fix is scheduled for v0.2.88, beside G-2's `Box(I) <: Iterator`.

- Filed: 2026-12-01 by lane `v83-coro-audit` from audit #2215 (finding 5), which found it with a `Coroutine(R)` twin on v0.2.82.
- Status: fixed 2026-12-11 by lane `gen23` (v0.2.88, beside GENERATORS G-2).
- Reproduces on v0.2.82 with the tree std, with a user-defined trait and no coroutine.
- No duplicate: no doc under `issues/` names a trait argument left unbound by the receiver.

## Reproducer

Three files, one trait `Feed :: (fn(comptime(R) : Type) -> comptime(Trait))(trait(Out : Type, feed : (fn(self : &mut Self, arg : R) -> Self.Out)))`, a concrete `Doubler <: Feed(i64)`, and the forwarding impl:

```yo ignore
Wrap :: (fn(comptime(T) : Type) -> comptime(Type))(struct(inner : T));
impl(
  generic(C : Type, R : Type),
  where(C <: Feed(R)),
  Wrap(C),
  Feed(R)(
    Out : C.Out,
    feed : (fn(self : &mut Self, arg : R) -> C.Out)(self.inner.feed(arg))
  )
);
```

- `issues/repros/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument-bound.yo`: `drive(&mut w)` with `drive :: (fn(generic(C : Type), c : &mut C, where(C <: Feed(i64)(Out := i64))) -> i64)(c.feed(i64(3)))`.
- `issues/repros/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument-method.yo`: `w.feed(i64(4))` on `w : Wrap(Doubler)`.
- `issues/repros/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument-control.yo`: the same program with `Feed` a trait with no parameter (`arg : i64`). It passes `yo check`, as `Box(I) <: Iterator` does.

Expected: both calls resolve through the forwarding impl with `C := Doubler`, `R := i64`.

## Output

```text
error[E0602]: Type Wrap(Doubler) does not implement required trait (Out : Type, feed : fn(self : &mut Self, arg : i64) -> Out).
  --> issues/repros/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument-bound.yo:29:53
```

```text
error[E0610]: No method "feed" on Wrap(Doubler): the type has no field or method with that name.
  --> issues/repros/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument-method.yo:32:9
```

With `Coroutine(R)` and `Box(C)` (the audit's probe) the same two failures read `E0602: Type Box(Mean) does not implement required trait Coroutine(i64)` and `E0623: \`b\` has type \`Box(Mean)\`, which has no member "resume"`. `YO_DEBUG_DISPATCH=1` shows `[bfta] fa=R … con_ta=[Mean]` and `[tm-end] recv=Box(Mean) … all_bound=false`.

## Root cause

`try_match_generic_impl` (`src/evaluator/values/impl.yo`) binds an impl's `generic` parameters from the receiver pattern (`Wrap(C)` binds `C := Doubler`) and then from the where-constraint pass, which can bind a parameter that occurs only in an associated-type binding (`where(I <: Iterator(Item := A))` binds `A` by checking `CountIter <: Iterator(Item := A)`). A parameter that occurs only as a TRAIT ARGUMENT, `R` in `C <: Feed(R)`, is bound by neither: checking `Doubler <: Feed(R)` with `R` abstract does not unify `Feed(R)` against `Doubler`'s `Feed(i64)` impl, and the matcher never sees the trait the caller asks for (`Feed(i64)` at the bound). The bindings loop finds `R` unbound (`all_bound = false`), and the impl silently never matches. A trait without parameters (`Iterator`) has nothing to leave unbound, which is why `Box(I) <: Iterator` works.

## Fix

`try_match_generic_impl` (`src/evaluator/values/impl.yo`) gains a fourth
recovery for a binder the receiver pattern, the type arguments and the
associated types leave open (`_bind_forall_from_trait_args`), reading it as a
trait argument:

- At a bound, from the trait asked for: `find_matching_generic_impl` hands
  the trait (`Feed(i64)`) to the match (`g_tmgi_wanted_trait`), and the
  impl's own trait `Feed(R)` is walked beside it member by member
  (`_bind_var_in_traits`), binding `R := i64`.
- At a method call, from the where clause's subject: the instances of the
  clause's trait that the bound subject implements (`_trait_instances_of`:
  its concrete impls, and each matching generic impl's trait with that
  impl's bindings substituted), each walked beside the clause's trait. One
  instance binds it; two that bind it differently leave it open (the call
  cannot choose without argument-driven dispatch).

A binder bound this way is then held to every where clause that names a
binder (`_trait_arg_clauses_hold`, through `_param_clause_holds`), since such
a clause is not enforced by the where pass: `Wrap(Flag)` with `Flag <:
Feed(bool)` only is no `Feed(i64)`.

Test: `tests/impl.test.yo`, "a forwarding impl binds the trait argument the
receiver does not name" (the bound, the method call, a second wrapped type
with another trait argument, and the predicate both ways). The three
reproducers now give: `-bound` and `-method` pass `yo check`, `-control`
still does.

## Notes for C-2

- To forward `Box(Dyn(Coroutine(R)(Yield := Y, Return := T)))`, the impl's `C` must be `C : ?Sized`, as `std/prelude.yo`'s `Box(T)` impls are (`impl(generic(T : ?Sized), …, Box(T), …)`).
- A trait parameter lets one type implement both `Coroutine(A)` and `Coroutine(B)` (TRAIT_COHERENCE rule 1). The associated-type registry is keyed by `(type id, label)` with no trait discrimination (`.github/instructions/yo-design.instructions.md`), so two such impls with different `Yield`/`Return` would collide there, and a direct `b.resume(x)` is ambiguous without argument-driven dispatch.
- Fallback if the matcher work slips: `b.*.resume(arg)` on the `Box` (audit #2215 ruling 11).
