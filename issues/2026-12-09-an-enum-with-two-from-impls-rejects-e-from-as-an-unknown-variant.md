# An enum with two `From` impls rejects `E.from(x)` as an unknown variant

**Severity:** S2 — a valid static call of a trait method that an enum implements twice (`E.from(x)` over `From(N)` and `From(i32)`) is rejected with a misleading E0402 "Enum variant not found"; the same call on a struct, or on an enum with one impl, compiles. Workaround: `(E <: From(N)).from(x)`, or `try`.

- Filed: 2026-12-09 by lane `v87-fx`, found while prototyping FX1 of `plans/backlog/EFFECT_TS_ADOPTION_CANDIDATES.md`. FX1's form ([VERDICTS-103](../plans/verdicts/VERDICTS-103.md)) is exactly this shape: one `impl` listing a `From` per source error, which `docs/*/ERROR_HANDLING.md` teaches.
- Status: open.
- Reproduces on the v0.2.85 seed with develop's std (`666973058`); hand-written impls, no derive involved.
- No duplicate: no doc under `issues/` names a static trait-method call on an enum that has several impls of the method.

## Reproducer

`tmp/fixme.yo`:

```yo
N :: enum(Down);
E :: enum(A(e : N), B(n : i32));
impl(E, From(N)(from : (e -> E.A(e : e))));
impl(E, From(i32)(from : (n -> E.B(n : n))));
main :: (fn() -> unit)({
  _x := E.from(N.Down);
  _y := E.from(i32(3));
});
export(main);
```

```text
$ yo check tmp/fixme.yo
error[E0402]: Enum variant "from" not found in enum E. Its variants: A, B.
  --> tmp/fixme.yo:6:11
  |
6 |   _x := E.from(N.Down);
```

Delete either impl and the file checks. Replace `E :: enum(…)` with `S :: struct(x : i32)` and two `From` impls and it checks.

## Root cause

`src/evaluator/exprs/property-access.yo`, the `Type.name` access on a type value. Both the struct/union branch and the enum branch first call `_try_resolve_associated_type`, which returns `false` on purpose when the type carries more than one registered method of that name (the "OVERLOAD DEFER" comment: leave the access unresolved so `function.yo`'s `_select_matching_overload` picks the impl by argument type). The struct branch then falls through and leaves the access unresolved. The enum branch instead consults the generic-impl registry (zero candidates for a concrete impl) and then raises `unknown_variant_message`, so the deferred overload never reaches the call site.

## Fix direction

In the enum branch, before the unknown-variant error, defer exactly as the struct branch does when the type's id-keyed registry holds more than one method of the name (`get_assoc_type_entries(&type_val_inner, name).len() > usize(1)`): return the expression unresolved. A test in `tests/` calls `E.from(x)` for both impls of a two-`From` enum.
