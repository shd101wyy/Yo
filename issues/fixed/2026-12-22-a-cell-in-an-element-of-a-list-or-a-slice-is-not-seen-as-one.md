# A cell in an element of a list or a slice is not seen as one

**Severity:** S1 — `yo check` accepts a store of a reference through `&ArrayList(Cell(Option(&T)))` or `&[Cell(Option(&T))]` whose owner outlives what the reference points into, and the next read of the cell is a stack-use-after-scope in safe code.

**Status:** Fixed in v0.2.96: the loan-facts pass decides (`plans/backlog/LOAN_FACTS_PASS.md` §8.5, item 2) and refuses it. Tests: `tests/origins/facts/review/cell-in-a-list-element-store.yo` (E0911), `tests/origins/facts/review/cell-in-a-slice-element-store.yo` (E0911), `tests/origins/facts/review/cell-in-an-element-set.yo` (E0911).

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor.

## Reproducer

`issues/repros/2026-12-22-a-cell-in-an-element-of-a-list-or-a-slice-is-not-seen-as-one.yo` (the list) and `…-slice.yo` (the slice). Check the slice form where it is: copied into `tmp/`, the written-spec rule (E0953) refuses it first. The list, in short:

```yo ignore
_put :: (fn(generic(p : Origin), xs : &ArrayList(Cell(Option(&(T, p)))), v : &(T, p)) -> unit)({
  xs(usize(0)).set(.Some(v));
});
{
  xs := T(n : i32(7), m : i32(0));
  r := &xs;
  _put(&c, r);
};
match(c(usize(0)).get(), .Some(v__) => _see(v__), .None => ());
```

`yo check` exits 0 for both. Compiled with `--sanitize address --optimize 0 --cc clang` and run, each reports:

```text
ERROR: AddressSanitizer: stack-use-after-scope on address 0x7bffb37ff100 at pc 0x5555556ccc38 bp 0x7bfff3ffebf0 sp 0x7bfff3ffebe8
READ of size 8 at 0x7bffb37ff100 thread T1
```

At `--optimize 1` the two programs run without a report. Over `&Array(Cell(Option(&(T, p))), n)` the same program is E0911 (not re-run here).

## Root cause

A `&` lend is a store path when its pointee holds an `UnsafeCell`. `type_holds_unsafe_cell` and `unsafe_cell_payload_types` (`src/types/utils.yo`) look in fields, payloads, tuples, arrays and a `Box`, and not in a slice's element or an `ArrayList`'s, which is behind the list's raw pointer.

## Fix

Both walks read the element of a slice and of an `ArrayList`, the one collection that carries an origin in its element. A fix of this shape was written on `v0293/array-origins-wall`, which never merged. Tests: the two reproducers as rows of `tests/origins/unsound/` (E0911), each with an accepted twin.
