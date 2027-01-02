# A closure returns a `&mut` reference through a `&` capture

**Severity:** S1 — safe code writes what a live `&` borrow reads: a use after free.

**Status:** fixed (v0.2.100). Found 2027-01-02 by an independent reader of the loan-facts pass, before the release. v0.2.99 refuses the program (E0912, by the tree borrow checker); only unreleased builds without that checker accept it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  v := String.from("a string that is long enough for the heap");
  h := &v;
  r := v.as_str();
  (f : Impl(Fn() -> &mut String)) = ({ h }() => &mut h.*);
  f().* = String.from("x");
  println(r);
});
export(main);
```

It was accepted, and `println(r)` read freed memory. The same with no capture list, with an entry that borrows (`{ h : &v }`), for a field, an element of a tuple, a `&T` parameter of the function around the closure, a closure in a closure, a `&mut` field behind the capture (`{ &h }() => &mut h.r.*`), an early `return`, `Option(&mut T)`, and for `FnMut` and `FnOnce`.

## Root cause

The mode of a projection's result is the evaluator's question (`_projection_mode_error`, `src/evaluator/builtins/ptr-fns.yo`): a `&mut` result needs a place that is reached through `&mut`. For a place rooted at a closure's capture it answered nothing, "the loan-facts pass says so". The pass says where a place may go and not what it may be used for, and the tree checker had refused the capture for a reason of its own.

## Fix

1. A capture that is a shared reference yields no `&mut` result (E0908).
2. The pass refuses every write through a `&` reference in the finished body (`src/evaluator/loans/modes.yo`): a store, a move, a drop or a `&mut` of a place with a `&` step and no raw pointer after it. A form that no rule of the evaluator names is refused there.

Tests: `tests/origins/unsound/mut-result-of-a-shared-capture*.yo`, 11 programs and two right ones.
