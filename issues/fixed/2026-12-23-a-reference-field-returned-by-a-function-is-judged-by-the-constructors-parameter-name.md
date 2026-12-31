# A reference field returned by a function is judged by its constructor's parameter name

**Severity:** S1: a function may return a reference of one origin under another one's name, and its caller reads a dropped value in safe code.

- Filed: 2026-12-23, found by lane `loans-relate`. v0.2.92 accepts it; compiled without optimization under ASan, the reproducer is a stack-use-after-scope. Fixed the same day.

## Reproducer

`issues/repros/2026-12-23-a-reference-field-returned-by-a-function-is-judged-by-the-constructors-parameter-name.yo`, in short:

```yo ignore
V2 :: (fn(comptime(p) : Origin, comptime(q) : Origin) -> comptime(Type))(struct(a : &(String, p), b : &(String, q)));
f :: (fn(generic(p : Origin, q : Origin), n : &V2(q, p)) -> &(String, p))(&n.a.*); // accepted
g :: (fn(generic(p : Origin, q : Origin), n : &V2(q, p)) -> &(String, q))(&n.a.*); // E0923
```

`n` is a `V2(q, p)`, so `n.a` points into `q`. The declaration of `f` is wrong and that of `g` is right. With other names for the parameters of `V2`, `r` and `s`, both are refused:

```text
error[E0923]: This projection's result is declared `&(T, q)`, and this place is what a reference field refers to, in the places of origin `r`, which that origin does not name: a result points only into the places its origin lists.
```

A nested holder, a method, the payload of a `match`, an element of an array or a list, a tuple, a `Box`, a `&mut` field and a destructured field behave in the same way. For a list's element the right declaration stays refused: `issues/fixed/2026-12-23-a-reference-field-of-a-list-element-is-returned-under-no-origin.md`.

## Root cause

`_field_origin_error` (`src/evaluator/builtins/ptr-fns.yo`) compares the origins of the reference field with those the result lists. It was given the field's type as the constructor declares it, `&(String, p)` in `V2(p, q)`, and read `p` as the function's own `p`.

## Fix

The check reads the field's type at the place, with the instance's arguments put in for the constructor's parameters (`_field_place_type`). A binding made by destructuring gets its field's type in the same way (`field_types_at_instance`).

`.Some(n.a)` as a result, and a store of `n.a` through a parameter, are another fault: `issues/fixed/2026-12-22-a-reference-read-out-of-a-parameters-referent-is-stored-under-another-origin.md`.

## Test

`tests/origins/unsound/field-origin-at-instance-*.yo`.
