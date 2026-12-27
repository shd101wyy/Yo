# A run-time value of a struct with a generic function field names a C function that is never emitted

**Severity:** S2 — `yo check` accepts the program and the C compiler refuses it.

**Found:** 2026-12-28, by the lane `v0296/checker-gaps`, writing a test of `issues/fixed/2026-12-07-a-function-whose-signature-binds-a-generic-is-accepted-for-any-function-typed-parameter.md`. It fails the same without that lane's changes. **Status:** OPEN.

## Reproducer

```yo
{ assert } :: import("std/assert");
H :: struct(f : (fn(generic(T : Type), x : T) -> T));
id :: (fn(generic(T : Type), x : T) -> T)(x);
main :: (fn() -> unit)({
  h := H(f : id);
  assert(h.f(i32(4)) == i32(4), "four");
});
export(main);
```

```text
error: use of undeclared identifier 'yo_id_12996922576998529193000000'
```

The same value as a definition, `h :: H(f : id);` at module level, compiles and runs: the call reads the function from the known value.

## Root cause

A generic function has no C function until a call instantiates it, so a field of a generic function type has nothing to hold at run time. `reject_generic_fn_item_at_slot` (`src/evaluator/utils.yo`) refuses a generic function for a slot of a plain function type and for a binding, and lets it through where the slot's own type is generic. That is right for a compile-time value and wrong for one that is built at run time, where the C writer prints the name of the uninstantiated function.

## Recommendation

Make a type with a field of a generic function type compile-time only, as a `Type` field makes it, so `h := H(f : id)` is the error a run-time binding of any compile-time value is.

## Test

The reproducer as a `comptime_expect_error` in `tests/type-soundness.test.yo`, and the module-level form beside it.
