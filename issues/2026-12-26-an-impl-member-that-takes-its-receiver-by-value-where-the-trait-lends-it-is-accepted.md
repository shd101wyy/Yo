# An impl member that takes its receiver by value where the trait lends it is accepted, and a `Dyn` call drops the receiver twice

**Severity:** S1: a program without `unsafe(...)` passes `yo check`, runs, and uses its receiver after it is freed.

- Filed: 2026-12-26, found while the annotation of a member literal was compared with its slot
  (`issues/fixed/2026-12-25-a-function-value-of-another-signature-fills-an-impl-fn-or-dyn-fn-slot.md`).
- Seen on a compiler built from `develop` after #2739 and on `v0294/fn-slot-signature` at 788f23e2fc. Open.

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

## Fix direction

Refuse a by-value receiver where the trait lends it, beside `_receiver_writes_where_trait_reads`. For a `Copy` receiver the
member works on a copy and nothing is dropped twice; whether to refuse it too, for one rule, is part of the fix. Not measured:
how many impls in `std`, `src` and `tests` take a receiver by value under a trait that lends it, and the opposite pair (a
`&Self` member of a by-value trait).
