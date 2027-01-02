# An annotation's origin is not compared with the value it is initialized with

**Severity:** S3 — a binding's declared origin is not checked against its first value; no unsound program is known, because the binding registers what the value holds.

**Status:** fixed in v0.2.100; seen on develop 7c281c71f9.

**Found:** 2026-12-22, by lane `array-origins`.

## Reproducer

```yo
T :: struct(n : i32, m : i32);
main :: (fn() -> unit)({
  base := T(n : i32(1), m : i32(0));
  xs := T(n : i32(7), m : i32(0));
  (h : Option(&(T, base))) = .Some(&xs);
});
export(main);
```

`yo check` exits 0 and reports only the unused binding. The same value as a second statement is refused:

```yo ignore
mut(h) := Option(&(T, base)).None;
h = .Some(&xs);
```

```text
error[E0923]: Cannot assign a value holding origin `xs` to `h`: its type is declared over `Option(&T)`, whose origin does not name `xs`, and a holder points only into the places its origin lists.
```

For a value whose type spells no origin, the annotation's is lost: after `(mut(h) : Option(&(T, base))) = _mk(rb);`, with `_mk : fn(generic(E : Type), e : E) -> Option(E)`, a later store through `&mut h` is judged as for a holder with an inferred origin (read from the code, not re-run).

## Root cause

The initialization compares the two types with origins ignored, as every assignability check does. The binding then takes the value's type, not the annotation's (`nv_value_ty` in `evaluate_assignment`, `src/evaluator/exprs/assignment.yo`; a tuple keeps the declared one). `bind` (`src/evaluator/utils.yo`) registers the value's roots and does not read the annotation's names.

## Fix

The loan-facts pass compares the value with the declared origin and refuses it. The tree borrow checker, which accepted it, is deleted in v0.2.100.

Test: `tests/origins/unsound/an-annotation-over-another-place.yo` (E0923).
