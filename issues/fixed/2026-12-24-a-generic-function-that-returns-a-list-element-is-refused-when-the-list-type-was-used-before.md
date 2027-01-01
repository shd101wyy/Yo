# A generic function that returns an element of its own list is refused when the list type was used before the call

**Severity:** S2 — a valid program is refused (E0911), and the verdict on a function depends on unrelated code that ran
through the checker before it.

**Found by:** the test of `issues/fixed/2026-12-24-a-function-with-an-ensures-that-ends-in-a-local-holding-a-reference-returns-its-address-in-c.md`,
2026-12-24. v0.2.92 does the same.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
g :: (fn(generic(T : Type), x : T, k : usize, ensures(k > usize(0))) -> (r : T))({
  mut(xs) := ArrayList(T).new();
  xs.push(x);
  y := xs.swap_remove(usize(0));
  y
});
main :: (fn() -> unit)({
  n := i32(7);
  mut(l) := ArrayList(&i32).new();
  l.push(&n);
  (q : &i32) = g(&n, usize(1));
  println(`${q.*}`);
});
export(main);
```

## Observed

```text
error[E0911]: Cannot bind `__yo_contract_ret_18` to `begin(xs := ArrayList(T).new(), xs.push(x), …)`: the value holds a reference …
```

Without the two lines that make and fill `l`, or with `l` an `ArrayList(&str)`, the program is accepted and prints 7.

## Cause

Not found yet. `ArrayList(&i32)`'s methods are instantiated before `g`'s body is checked, so a table keyed by the
instance or by a token of `std/collections/array-list.yo` (what `swap_remove`'s result borrows) is the first place to
look: `g`'s `y` is then taken to borrow `xs`.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-generic-function-that-returns-a-list-element-is-refused-when-the-list-type-was-used-before.yo` (`scripts/origins-unsound.sh`).
