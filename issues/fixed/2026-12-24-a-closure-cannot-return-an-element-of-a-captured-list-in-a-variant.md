# A closure cannot return an element of a captured list in a variant

**Severity:** S2: a valid program is refused.

**Found:** 2026-12-24, by lane `named-origins`, with `issues/fixed/2026-12-24-a-reference-read-out-of-a-list-by-index-holds-no-loan.md`. v0.2.92 accepts the program below, and accepts it as well when `k` holds a reference to a local that is gone. Both are refused now.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  x := String.from("x, long enough to be on the heap");
  mut(k) := ArrayList(&str).new();
  k.push(x.as_str());
  (g : Impl(Fn() -> Option(&str))) = ({ &k }() => Option(&str).Some(k.*(usize(0))));
  match(g(), .Some(r) => println(r), .None => ());
});
export(main);
```

```text
error[E0912]: Cannot return a value holding `k`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
```

`({ r }() => Option(&str).Some(r))` with a captured reference `r` is refused in the same way, by v0.2.92 too.

A store is held to the same: `o.* = .Some(k.*(usize(0)))` in a closure that captures `{ &mut o, &k }` makes `o` hold `k`, so `o` may not outlive the list, although what it holds would.

## Root cause

The closure's type says `Option(&str)`, whose origin is elided, and the closure has no parameter that could give it. A call `g()` therefore takes nothing from the closure, so the caller could not see that the result points into `x`. Refusing the return (`return_check`, `src/evaluator/utils.yo`) is what keeps the wrong program out.

## Fix direction

Let the result of a call of a closure value hold what the closure's captures hold when the result's origin is elided or names a captured place. Then the return is judged at the call, and this program can be accepted while its wrong twin is E0911 at the store. The row `tests/origins/unsound/element-read-closure-result.yo` is that twin. The store needs the elements of a captured list to stand for what the enclosing list holds, which the check of a store through a capture (`_capture_store`) takes for a local of the closure today.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-closure-cannot-return-an-element-of-a-captured-list-in-a-variant.yo` (`scripts/origins-unsound.sh`).
