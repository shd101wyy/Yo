# `a == b` on two tuples is E0601 "Expected: bool, Given: unit" at the operator

**Severity:** S3 — a misleading diagnostic: the program is correctly rejected (a tuple has no `Eq` or `Ord` impl), but the message sends the reader to a type mismatch instead of the missing trait.

**Fixed (2026-12-31):** tuples of 2 to 4 `Eq` elements compare since v0.2.91, and an element with no `Eq` is E0610 naming the operator. Pinned in `tests/tuple-trait-impls.test.yo`.

- Filed: 2026-12-16 from the language-feature gap audit (G3).
- Status: open when filed.
- No duplicate: nothing in `issues/` quotes "Expected: bool" with "Given: unit".
- The missing impls are `issues/fixed/2026-12-16-tuples-implement-no-eq-ord-hash-default-or-debug.md`; once they land this diagnostic is reachable only for a tuple with an element that lacks the trait.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  a := (i32(1), i32(2));
  b := (i32(1), i32(2));
  assert(a == b, "tuple eq");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`, 2026-12-16:

```text
error[E0601]: Cannot unify incompatible types:
Expected: "bool"
Given: "unit"
   --> tmp/fixme.yo:11:12
   |
11 |   assert(a == b, "tuple eq");
   |            ^^
```

`a < b` is the same error at the `<`. For every other type with no `Eq` the operator reports E0610 `No matching call found for operator "==" with receiver type "HashMap(String, i32)"`, and `HashSet(Tuple(i32, i32))` reports E0602 naming the missing `==`.

## Root cause

To confirm. The tuple operand reaches an operator path that resolves to a call returning `unit` instead of reporting "no matching call", so the unit result meets `assert`'s `bool` parameter. The fix routes the tuple case through the same "no matching call for operator" report as the other types.

## Test

Lands with the fix: a `tests/cli-cases/` golden for `(i32(1), i32(2)) == (i32(1), i32(2))` while tuples have no `Eq` (it then expects E0610 naming the operator and the receiver type), replaced by the tuple-trait row of the tuple doc once that lands, and kept as a negative case on a tuple whose element lacks `Eq`.
