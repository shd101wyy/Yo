# An annotation's origin is not compared with the value it is initialized with

**Severity:** S3: a binding's declared origin is not checked against its first value, and for a call's result the value's origins replace it. No unsound program is known: the binding registers what the value holds, so the borrow is tracked under its true origin.

**Found:** 2026-12-22, by lane `array-origins`.

## Reproducer

```yo ignore
base := T(n : i32(1), m : i32(0));
xs := T(n : i32(7), m : i32(0));
(h : Option(&(T, base))) = .Some(&xs);
```

`yo check` accepts it. `h = .Some(&xs);` as a second statement is E0923, "its type is declared over `Option(&T)`, whose origin does not name `xs`".

For a value whose type spells no origin, the annotation's is lost: after `(mut(h) : Option(&(T, base))) = _mk(rb);`, with `_mk : fn(generic(E : Type), e : E) -> Option(E)`, a store of `&xs` through `&mut h` is judged as for a holder with an inferred origin. It is E0911 when `xs` ends before `h`, and accepted when it does not. With `.Some(rb)` as the value the same store is E0923, "the origin `p` is fixed to `base`".

## Root cause

The initialization compares the two types with origins ignored, as every assignability check does. The binding then takes the value's type, not the annotation's (`nv_value_ty` in `evaluate_assignment`, `src/evaluator/exprs/assignment.yo`; a tuple keeps the declared one). `bind` (`src/evaluator/utils.yo`) registers the value's roots and does not read the annotation's names.
