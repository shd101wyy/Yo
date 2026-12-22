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

A declared union is lost too, in the other direction: `(mut(h) : Option(&(T, (xs, base)))) = _mk(&xs);` followed by a store of `&base` through `&mut h` is E0923, "the origin `p` is fixed to `xs`", though the annotation lists `base`.

## Root cause

Observed only. The initialization compares the two types with origins ignored, as every assignability check does. The binding's own comparison (`bind`, `src/evaluator/utils.yo`) registers the value's roots and does not read the annotation's names. The likely place where the annotation's type is replaced is `attach_temp_variable_to_expr`'s `variable_set_value_type(&existing_var, effective_ty)`, not confirmed.
