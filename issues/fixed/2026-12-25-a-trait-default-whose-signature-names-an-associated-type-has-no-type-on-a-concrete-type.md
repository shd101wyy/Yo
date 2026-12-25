# A trait default whose signature names an associated type has no type on a concrete type

**Severity:** S2: a valid program is rejected, or emits invalid C. v0.2.93 is affected.

**Fixed:** 2026-12-25, v0.2.95.

Found 2026-12-25 by lane opaque-last, writing `tests/trait-default-order.test.yo`.

## Reproducer

```yo
{ assert } :: import("std/assert");
Got :: trait(
  Item : Type,
  at : (fn(self : &Self, i : usize) -> Self.Item),
  (first : (fn(self : &Self) -> Self.Item)) ?= (self -> self.at(usize(0)))
);
C :: struct(n : i32);
impl(C, Got(Item : i32, at : (fn(self : &Self, i : usize) -> i32)(self.n + i32(i))));
main :: (fn() -> unit)({
  c := C(n : i32(4));
  a := c.first();
  assert(a == i32(4), "the default over it");
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types:
Expected: "bool"
Given: "unit"
```

With `(a : i32) = c.first();` the C calls a function that is not declared.

## Root cause

The `impl` registers a default it takes with the trait's signature, `Self` replaced by the receiver (`src/evaluator/values/impl.yo`). The associated type stayed the trait's own `Item`, where a member the `impl` writes has it replaced.

## Fix

The default's signature gets the associated types of the `impl` as a written member's does (`_substitute_assoc_in_method_ty`).

## Test

`tests/trait-default-order.test.yo`, "a later member over an associated type".
