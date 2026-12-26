# An impl member that takes its receiver by value where the trait lends it is accepted, and a `Dyn` call drops the receiver twice

**Severity:** S1: a program without `unsafe(...)` passes `yo check`, runs, and uses its receiver after it is freed.

- Filed: 2026-12-26, found while the annotation of a member literal was compared with its slot
  (`issues/fixed/2026-12-25-a-function-value-of-another-signature-fills-an-impl-fn-or-dyn-fn-slot.md`).
- Seen on a compiler built from `develop` after #2739 and on `v0294/fn-slot-signature` at 788f23e2fc. Fixed the same day (v0.2.95).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Name :: struct(text : String);
Speak :: trait(size : (fn(self : &Self) -> usize));
impl(Name, Speak(size : (fn(self : Self) -> usize)(self.text.len())));
main :: (fn() -> unit)({
  n := Name(text : `a heap string ${i32(7)}`);
  (o : &Dyn(Speak)) = dyn(&n);
  println(&o.*.size());
  println(&n.text);
});
export(main);
```

`yo compile --sanitize address` accepts it, and the program stops with:

```text
ERROR: AddressSanitizer: heap-use-after-free
```

With a receiver whose `Drop` prints, one value prints `drop` twice.

## The callers

| The call | Verdict |
| --- | --- |
| through `&Dyn(Speak)` | runs; the member drops the receiver, then its owner drops it again |
| through a generic body, `x : &T` with `T <: Speak` | E0901 inside the generic body, at a call the trait allows |
| directly, `n.size()` | moves `n`, as the member's own signature says |

## Root cause

`_with_receiver_mode_of` (`src/evaluator/values/impl.yo`) lets an impl choose its receiver's mode: before the member's type is
compared with the trait's, the member's receiver takes the trait's mode. A direct call adapts to the member's own signature. A
call through the trait does not: it passes the borrow the trait promises. `_receiver_writes_where_trait_reads` refuses the
`&mut Self` member of a `&Self` trait for that reason (`issues/fixed/an-impl-may-write-a-receiver-its-trait-lends-read-only.md`).
A `Self` member of a `&Self` or `&mut Self` trait has the same defect and is not refused.

## Fix

`_receiver_taken_where_trait_lends` (same file) finds a member whose receiver is by value where the trait's is a borrow, however
the member is written: a function with its type (`Self` or the type's name), a named function, a generic function. It is
E0602 when what the trait lends is not `Copy`. A `Copy` value is copied out of the borrow, as any `Copy` argument is: a member
`self : *Self` of a trait that declares `self : &*Self` takes the pointer, whatever it points at, and std's
`Pattern` impl for `rune` relies on that.

The question is asked when no impl or derive statement of the type is running any more (`_judge_taken_receivers`, called from
`after_impl_statement` in `src/evaluator/context.yo`), because a `derive(T, Copy, Clone)` written below the impl is not
registered before that.

Already refused before this fix, and still: a literal that writes the wrong receiver type is E0601, `own(self)` is E0009, and
the member of a generic impl (`impl(generic(T : Type), Wrap(T), ...)`) is E0901 at the `Dyn` or in the generic body that calls it.
A `&Self` member of a trait that takes `self : Self` stays accepted: the caller gives the value away and its owner drops it once.

## Test

`tests/impl-receiver-by-value.test.yo`.
