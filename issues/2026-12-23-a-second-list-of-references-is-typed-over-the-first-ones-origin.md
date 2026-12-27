# A second list of references is typed over the first one's origin (E0923)

**Severity:** S2: a right program is refused, depending on what stands before it.

- Filed: 2026-12-23, found while reading a gate of the S1 `issues/fixed/2026-12-23-a-field-of-a-second-generic-instance-names-the-first-ones-origin.md`.
- Status: open; the same on develop 29e52ed805 (2026-12-25). A fix is written on the held branch `v0294/named-origins`, which lands after the loan-facts pass decides (VERDICTS-135).

## Reproducer

`issues/repros/2026-12-23-a-second-list-of-references-is-typed-over-the-first-ones-origin.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  x := i32(1);
  mut(xs) := ArrayList(&(i32, x)).new();
  xs.push(&x);
  n := i32(3);
  mut(ys) := ArrayList(&(i32, n)).new();
  ys.push(&n);
});
export(main);
```

```text
error[E0923]: `&n` carries origin `n`, outside `x`: the origin `x` is fixed to `x` by `ys`, and an origin reached through a `&mut` pointee or under an `UnsafeCell` is invariant: widening it would let that argument hold a reference past `n`'s scope.
```

`ys` has the type `ArrayList(&(i32, x))`. An annotation, `(mut(ys) : ArrayList(&(i32, n)))`, does not help, and a later `ArrayList(&i32).new()` is refused too. A list of a holder that declares its origin, `ArrayList(H(n))`, is refused in the same way. The first list of a program is not affected.

## Root cause

A specialized method is shared by the instances whose types differ in origins only. `new` was specialized for `ArrayList(&(i32, x))`, so its result type names `x` at every later call. `elide_callee_origin_names` (`src/evaluator/utils.yo`) elides the origins of a result type that are the callee's own, and knew only its parameters and binders.

## Fix

On that branch: `_impl_header_origin_names_into`, the fix of `issues/fixed/2026-12-23-a-local-bound-to-a-members-self-result-is-typed-over-the-impls-own-origin.md`: an origin that the method's type names and the receiver does not, here the type `ArrayList(&(i32, n))` before `.new`, is elided in the result. What the list holds is then inferred from what is pushed.

## Test

On that branch: `tests/origins/unsound/second-list-*.yo`.
