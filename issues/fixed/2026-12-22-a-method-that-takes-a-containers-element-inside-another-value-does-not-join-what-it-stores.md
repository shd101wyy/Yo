# A method that takes a container's element inside another value does not join what it stores

**Severity:** S1: `yo check` accepts a store of a shorter-lived reference into a container of references. The container's next read is a stack-use-after-scope in safe code. `ArrayList.append` has the hole.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor. v0.2.91 and the v0.2.92 candidates accept it.

## Reproducer

`tests/origins/unsound/list-append-of-a-shorter-lived-list.yo`, in short:

```yo ignore
mut(h) := ArrayList(&T).new();
{
  xs := T(n : i32(7), m : i32(0));
  mut(z) := ArrayList(&T).new();
  z.push(&xs);
  h.append(&mut z);
};
_see(h(usize(0)));
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. The same store by `h.push(&xs)` is E0911. A user's container fails for every wrapped form: a method that takes `Option(E)`, `Tuple(E, i32)`, `&Option(E)`, `&Array(E, n)` or `&Self`.

## Root cause

A method of a generic impl writes no origin, so `_lend_through_solve` (`src/evaluator/calls/function.yo`) finds what a `&mut Self` may take in by comparing types: an argument joins the container when the argument's own type is one of the container's type arguments. `&T` is a type argument of `ArrayList(&T)`. `Option(&T)` and `ArrayList(&T)` are not, so those arguments joined nothing. `_static_type_argument_stores` compared the same way, for a container declared over `static`.

## Fix

Both compare every part of the argument's type that carries a reference (`_storable_parts_into`: the type itself, what it refers to, and their `origin_parts`). When the part lies behind the argument's own reference, what joins the container is what the value behind it holds (`reference_pointee_held_into`), not that value's place: `h.append(&mut z)` ties `h` to `xs`, not to `z`.

An argument that a method only reads joins too, as a by-value `v : E` always has: the signature does not say that nothing is kept.

## Tests

`tests/origins/unsound/container-store-of-wrapped-element-*.yo` and `list-append-of-a-shorter-lived-list.yo`, each with a `-pos` control.
