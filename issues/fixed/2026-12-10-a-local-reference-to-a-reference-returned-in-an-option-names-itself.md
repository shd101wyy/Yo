# A local reference to a reference put into a returned `Option` names the local itself (E0912)

**Severity:** S2. A correct program is rejected. A local that holds a `&&T` cannot be returned inside a composite, so
the generic spelling `y := &self.x; .Some(y)` of a lending getter fails at `T := &U`.

Found 2026-12-10 by the v0.2.87 lane `refcollapse` while extending P3 to every place
(`issues/fixed/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md`). It reproduces
on a develop build at 11fb9c773, with no generics and no field lend involved.

## Reproducer

`tests/origins/accepted/a-local-reference-to-a-reference-returned-in-an-option-names-itself.yo`:

```yo
{ assert } :: import("std/assert");
g :: (fn(rr : & &i32) -> Option(& &i32))({
  y := rr;
  .Some(y)
});
main :: (fn() -> unit)({
  x := i32(1);
  r := &x;
  o := g(&r);
  assert(match(o, .Some(q) => (q.*.* == i32(1)), .None => false), "the payload refers to r");
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `y`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
  --> tests/origins/accepted/a-local-reference-to-a-reference-returned-in-an-option-names-itself.yo:4:3
```

`y := &rr.*` fails the same way. With `YO_DEBUG_ORIGIN=1` the payload's origin is `[rr(imm), y(imm)]`: `rr` is right,
and `y` is the local's own place. The same shape over `&i32` (`y := &r.*; .Some(y)` with `r : &i32`) checks.

## Root cause (not located)

The constructor's T9 path types the bare read of `y` at the `&&i32` field as a reference read
(`is_reference_read`) and records it as the argument's converted runtime type. `origin_of`'s R-LEND recorded form
(`src/evaluator/utils.yo`, `_origin_of_into`) then reads that record as a lend of the place `y` and pushes `y`. The
`&i32` twin must take another route, through the referent's place, and the difference has not been traced. A
`YO_PROBE_FL`-style trace at the recorded-form push and at the atom branch (`_holder_roots_into`) on both programs is
the next step.

## Test

The fix adds the reproducer as a test row, beside the getters' rows in `tests/borrow-spelling.test.yo`
("a generic body lends a field of reference type as a reference to it"), with `get_via_local`'s spelling
`y := &self.x; .Some(y)` restored.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-local-reference-to-a-reference-returned-in-an-option-names-itself.yo` (`scripts/origins-unsound.sh`).
