# A generic impl is not checked against its trait's bound on `Self`

**Severity:** S2: `yo check` accepts an impl that breaks its trait's `where(Self <: X)`. The error
appears only where something needs `X` of the type, away from the impl.

- Found 2026-12-23 beside `issues/fixed/2026-12-22-an-impls-associated-type-is-not-checked-against-the-traits-bound-on-it.md`.
- Status: fixed 2026-12-30 (v0.2.99): `_check_associated_type_bounds` judges every bound on `Self` for a generic impl. Test: `tests/type-soundness.test.yo`.

## Reproducer

`issues/repros/2026-12-23-a-generic-impl-is-not-checked-against-its-traits-bound-on-self.yo`:

```yo
A :: trait(a : (fn(self : &Self) -> i32));
B :: trait(b : (fn(self : &Self) -> i32), where(Self <: A));
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), H(T), B(b : (fn(self : &Self) -> i32)(i32(1))));
main :: (fn() -> unit)({
  h := H(i32)(v : i32(1));
  _ := h.b();
});
export(main);
```

`yo check` exits 0. `H(T)` has no `A`, which `B` requires. The same impl on a type that is not generic
is refused:

```text
error[E0602]: Type "H" does not implement required constraint "A" from trait "B"'s where clause.
```

## Cause

`_check_associated_type_bounds` (`src/evaluator/values/impl.yo`) runs for generic impls too, but it reads
a bound on `Self` only when the bound names an associated type. The check of a plain `Self <: X` runs on
the path for impls that are not generic.

## Fix

Prove each `self_constraints` clause at the generic impl as well, with the impl's own `where` as the
hypotheses. The impl of `X` may stand below in the module, so the check needs the forcing
`force_pending_impls_of_trait` does.
