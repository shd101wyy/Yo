# Two generic inherent impls that cover one type may define one member, and the first one written runs

**Severity:** S1: the member of another impl runs, with no diagnostic; which one depends on the order of the two impls.

Found 2026-12-25 by lane impl-resolution. Measured with the released v0.2.93.

## Reproducers

```yo
{ println } :: import("std/fmt");
_G :: (fn(comptime(T) : Type) -> comptime(Type))(struct(a : T));
impl(generic(T : Type), _G(T), un : (fn(self : &Self) -> i32)(i32(1)));
impl(generic(T : Type), _G(Option(T)), un : (fn(self : &Self) -> i32)(i32(2)));
main :: (fn() -> unit)({
  g := _G(Option(i32))(a : .Some(i32(1)));
  println(g.un());
});
export(main);
```

It prints 1. Expected: E0612 at the second impl, naming `un`.

With one receiver and two bounds,

```yo ignore
impl(generic(T : Type), where(T <: M1), _G(T), un : …);
impl(generic(T : Type), where(T <: M2), _G(T), un : …);
```

the impls are legal (`plans/reference/FUNCTION_OVERLOADING_POLICY.md`), but on a `_G(i32)` whose `i32` meets both
bounds `g.un()` runs the first. Expected: the call is an error that names both impls, as it is for two inherent blanket
impls (E0616, `docs/en-US/TRAITS.md`, "Coherence").

## Root cause

`_check_generic_impl_coherence` (`src/evaluator/values/impl.yo`) compares inherent generic impls by a text of the
receiver, the bounds and the member name, so only identical headers collide. `_drop_where_failed_candidates` leaves
out an impl whose bounds fail; when both hold, the first candidate is taken.

## Fix

Fixed 2026-12-25 (v0.2.95): a member that two overlapping inherent impls define is E0612 at the second one, which names
the member and the shared type. Over one receiver with two bounds, the call on a type that meets both is E0616, as for
blanket impls. Test: `tests/impl-overlap.test.yo`.
