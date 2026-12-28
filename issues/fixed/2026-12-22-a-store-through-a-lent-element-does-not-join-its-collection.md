# A store through a lent element does not join its collection

**Severity:** S1 — `yo check` accepts a call that stores a reference in an element of a collection which outlives what the reference points into, and the collection's next read is a stack-use-after-scope in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/lent-array-element-store.yo` (E0911), `tests/origins/facts/review/lent-list-element-store.yo` (E0911).

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

`issues/repros/2026-12-22-a-store-through-a-lent-element-does-not-join-its-collection.yo` (an `ArrayList`) and `…-array.yo`. Check them where they are: copied into `tmp/`, the written-spec rule (E0953) refuses them first. In short:

```yo ignore
_set :: (fn(generic(x : Origin), d : &mut&(T, x), v : &(T, x)) -> unit)({
  d.* = v;
});
{
  xs := T(n : i32(7), m : i32(0));
  r := &xs;
  _set(&mut h(usize(0)), r);
};
v__ := h(usize(0));
```

`yo check` exits 0 for both. Compiled with `--sanitize address --optimize 0 --cc clang` and run (the list, then the array):

```text
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb37ff100 at pc 0x5555556774a5 bp 0x7bfff3ffec70 sp 0x7bfff3ffe430
READ of size 8 at 0x7bffb37ff100 thread T1
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb35ff060 at pc 0x5555556764a5 bp 0x7bfff3ffec90 sp 0x7bfff3ffe450
READ of size 8 at 0x7bffb35ff060 thread T1
```

At `--optimize 1` both programs run without a report.

## Root cause

`lend_through` (`src/evaluator/calls/function.yo`) joins what a callee may store into the holder that a `&mut` argument belongs to. It finds the holder with `_field_path_root`, which walks field steps only, so `h(i)` has no holder and nothing is joined.

## Fix

`_field_path_root` walks an element step too: a read of an array's element or of an `Index` impl's. The join never replaces what the holder held. A fix of this shape was written on `v0293/array-origins-wall`, which never merged. Tests: the reproducers as rows of `tests/origins/unsound/` (E0911), each with an accepted twin.
