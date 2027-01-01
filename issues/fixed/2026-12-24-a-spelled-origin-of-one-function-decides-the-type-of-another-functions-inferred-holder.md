# A spelled origin in one function decides the type of an inferred holder in another

**Severity:** S2 — a valid program is rejected (E0923) because an earlier, unrelated function spells an origin in the same instance (`Box(&(i32, x))`); exchanging the two functions makes it compile.

Found 2026-12-24 by lane ir-routing. Seen on the v0.2.92 release and on develop 177afb9393.

## Reproducer

```yo
named :: (fn() -> unit)({
  x := i32(1);
  (slot : Box(&(i32, x))) = Box.new(&x);
  _ := slot.*.*;
});
inferred :: (fn() -> unit)({
  x := i32(1);
  y := i32(2);
  mut(b) := Box.new(&x);
  b = Box.new(&y);
  _ := b.*.*;
});
main :: (fn() -> unit)({
  named();
  inferred();
});
export(main);
```

`yo check` gives:

```text
error[E0923]: Cannot assign a value holding origin `y` to `b`: its type is declared over `Box(&i32)`, whose origin does not name `y`, and a holder points only into the places its origin lists.
```

`b` declares no type. With `inferred` written before `named` the file checks, and each function checks alone.

## The other direction, and more than one file

`yo check a.yo b.yo` evaluates both files in one process, so the same happens between files:

- `tests/origins/unsound/o7-assoc-user-trait-nested.yo` before `pattern-binding-as-binder-pos.yo`, a file that
  expects `accept`: E0923 at line 25 (``Cannot assign a value holding origin `ys` to `h` ``).
- `b1-box-inner-scope-root.yo` before `b1-box-store-widen.yo`: the second file is rejected with E0911 and not with
  its E0923. Here the inferred instance came first, and the holder that spells `Box(&(i32, x))` lost its origin.

In that second shape the program is still rejected, by the flow rule. No unsound program was found that is accepted
because a spelled origin was lost, and only that one shape was looked at. If one exists this is an S1.

Eleven of the 695 rejecting files of `tests/origins/unsound/` with an owned code got a wrong first code when all of
them were checked in one process. `scripts/origins-unsound.sh` checks one file a process and does not see it.

## Root cause (not located)

By reading: the constructor memo compares type arguments with origins erased (`_ctfe_args_equal`,
`src/evaluator/calls/comptime-fn.yo`), so `Box(&i32)` and `Box(&(i32, x))` share the instance of the first call. A
hit is repaired by `_restamp_instance_origins`, which replaces `type_arguments` alone and keeps the first call's
`field_types`. Whether the wrong origin comes from there or from the specialization of `Box.new` was not tested.

Same family: `issues/fixed/2026-12-08-a-tuple-of-references-spelled-with-self-is-conflated-with-the-same-tuple-over-an-impl-origin.md`.
The state shared between files in general is `issues/check-of-the-tests-directory-leaks-state-between-files.md`.

## Test

The reproducer belongs in `tests/origins/unsound/` as an `accept` file, with the fix. It fails today.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-spelled-origin-of-one-function-decides-the-type-of-another-functions-inferred-holder.yo` (`scripts/origins-unsound.sh`).
