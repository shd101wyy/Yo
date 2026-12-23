# A member that returns `Self` may lend its receiver's own storage when `Self`'s definition elides a `&` (use after free in safe code)

**Severity:** S1 — a safe program is accepted by `yo check` and reads freed memory: a member typed `-> Self` returns a value that points into the receiver, and a generic caller, typed by `T`, keeps it after the receiver is gone.

- Filed: 2026-12-22, found while building O7-c (`plans/verdicts/VERDICTS-131-what-an-impl-member-may-return.md`).
- Status: open. Present in v0.2.91.

## Reproducer

`issues/repros/2026-12-22-a-member-that-returns-self-may-lend-its-receivers-own-storage.yo`. The part that matters:

```yo
H :: struct(own : Box(i32), r : &i32);
Dupl :: trait(dupl : (fn(self : &Self) -> Self));
impl(H, Dupl(dupl : (fn(self : &Self) -> Self)(H(own : Box.new(i32(1)), r : &self.own.*))));
```

`yo check` exits 0. Compiled with `--sanitize address` (seed v0.2.91), the read of `keep.r.*` after `h` is dropped reports `heap-use-after-free`.

## Root cause

`H`'s definition leaves the origin of `r` to elision, so `Self` has one origin that no signature can name. The member's `-> Self` is the trait's result, and O7-c compares two equal types. What is wrong is the body: its result check reads the elided origin inside `Self` as O2's union of the reference parameters, which contains `self`'s own place. A generic caller's result is a plain `T`, which holds what `T` holds and nothing of the call.

The body check cannot tell the two cases apart today: a value read out of `self` (`H(own : …, r : self.r)`, every `derive(Clone)`) and one that lends `self`'s storage are both rooted at `self`.

`_origin_position_excess` (`src/evaluator/values/impl.yo`) therefore accepts two elided origins inside `Self` (`_OriginAt.wanted_self`).

## Fix

Read `Self`'s hidden origin as one rigid origin in a member's body (`rigid_param_slot` names it for a parameter already), give `self.r` that origin, and check the result against it. `H(own : …, r : self.r)` then fits and `&self.own.*` does not (E0923).

## Test

The reproducer as a must-reject row in `tests/origins/unsound/`, with `H(own : self.own.clone(), r : self.r)` as its accept control.
