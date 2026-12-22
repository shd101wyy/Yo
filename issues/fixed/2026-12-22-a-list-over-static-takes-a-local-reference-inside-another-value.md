# A list over `static` takes a local reference inside another value

**Severity:** S1: `yo check` accepts a store of a local's reference into a container declared over the empty origin `static`. The container's next read is a stack-use-after-scope in safe code.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor. v0.2.91 and the v0.2.92 candidates accept it.

## Reproducer

`tests/origins/unsound/static-list-append.yo`, in short:

```yo ignore
(mut(h) : ArrayList(&(T, static))) = ArrayList(&(T, static)).new();
{
  xs := T(n : i32(7), m : i32(0));
  mut(z) := ArrayList(&T).new();
  z.push(&xs);
  h.append(&mut z);
};
_see(h(usize(0)));
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. `h.extend_from_slice(z.as_slice())` and `h.resize(n, &r)` are accepted too, with the same ASan report (v0.2.91). `h.push(&xs)` and `h.extend(z)` are E0923.

## Root cause

A container over `static` holds nothing that borrows a place, so each argument its method may store is checked against that (`_static_type_argument_stores`, `src/evaluator/calls/function.yo`). An argument counted only when its own type, less a `&mut`, is one of the container's type arguments. `&T` is a type argument of `ArrayList(&(T, static))`. `&mut ArrayList(&T)`, `&[&T]` and `&(&T)` are not, so those arguments were not checked.

The same gap for a container whose origin is inferred is `issues/fixed/2026-12-22-a-method-over-a-type-parameter-does-not-relate-its-arguments-at-the-call.md`.

## Fix

Every part of the argument's type that carries a reference is compared (`_storable_parts_into`: the type itself, what it refers to, and their `origin_parts`). A part behind the argument's own reference is judged by what the lent value holds (`_static_referent_offense` over `lent_value_held_into`): for `&mut z` what `z` holds, for a projection call (`z.as_slice()`) what its arguments hold.

A part the slot spells over `static` is compared too. A method specialized for a container over `static` first is shared by every other instance, because `type_key` keeps no static bit, and its slot `s : &[&(T, static)]` then says nothing about the argument. Leaving those parts out let `h.extend_from_slice(z.as_slice())` through while `h.extend_from_slice(&z.*)` was E0923.

## Tests

`tests/origins/unsound/static-list-append.yo` and `static-list-extend-from-slice.yo`, each with a `-pos` control. `resize` has no row: the C of its control does not compile (`issues/2026-12-22-resize-of-a-list-of-static-references-emits-invalid-c.md`).
