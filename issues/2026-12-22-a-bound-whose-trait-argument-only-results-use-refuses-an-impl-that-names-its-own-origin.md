# A bound refuses an impl that names its own origin in a trait argument, even when the trait's members only return it (E0602)

**Severity:** S2 — valid code is refused: a source that lends what it holds can be used through a bound only when the trait types the item by an associated type, not by a trait argument.

- Filed: 2026-12-22, from VERDICTS-131 §4.
- Status: open. Present in v0.2.91. Lifting it accepts new programs, so it waits for its own change.

## Reproducer

`issues/repros/2026-12-22-a-bound-whose-trait-argument-only-results-use-refuses-an-impl-that-names-its-own-origin.yo`:

```yo ignore
impl(generic(p : Origin), W(p), Pull(&(i32, p))(pull : (fn(self : &Self) -> Option(&(i32, p)))(.Some(self.r))));
_from :: (fn(generic(E : Type, S : Type), a : &mut Bx(E), s : &S, where(E <: Copy, S <: Pull(E))) -> unit)(…);
```

```text
error[E0602]: Type W(origin(x)) does not implement required trait (pull : fn(self : &Self) -> Option(&i32)): this impl ties the argument's origin to `W`'s own; the bound asks for any origin at each call (member "pull", origin `p`).
```

The same program with an associated type (`Pull2(Item := E)`, `tests/origins/unsound/o7c-item-spelled-pos.yo`) is accepted.

## Root cause

O7-b (`impl_bound_origin_tie`, `src/evaluator/values/impl.yo`) asks that an elided origin in a bound's trait argument be free in the impl, because a member that TAKES the argument may keep it. `pull` only returns it.

## Fix

A bound whose trait argument is a type variable of the signature, and which the trait's members use in results only, is satisfied by an impl that names an origin of its header there; the origins unify at the call. `tests/origins/unsound/o7c-argument-spelled-neg.yo` is then E0911 and the reproducer is accepted. Until then E0923's help at an impl points to the associated-type form.
