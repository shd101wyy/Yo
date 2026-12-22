# A cell in an element of a list or a slice is not seen as one

**Severity:** S1: `yo check` accepts a store of a reference through `&ArrayList(Cell(Option(&T)))` or `&[Cell(Option(&T))]` whose owner outlives what the reference points into. The next read of the cell is a stack-use-after-scope in safe code.

**Found:** 2026-12-22, by lane `array-origins`, in a probe of every origin walk against every type constructor. The v0.2.92 candidates accept both.

## Reproducer

`tests/origins/unsound/list-of-cells-store.yo` and `slice-of-cells-store.yo`, in short:

```yo ignore
_put :: (fn(generic(p : Origin), xs : &ArrayList(Cell(Option(&(T, p)))), v : &(T, p)) -> unit)({ xs(usize(0)).set(.Some(v)); });
{
  xs := T(n : i32(7), m : i32(0));
  _put(&c, &xs);
};
match(c(usize(0)).get(), .Some(v) => _see(v), .None => ());
```

`yo check` exits 0. Compiled with `--sanitize address` and run: `AddressSanitizer: stack-use-after-scope`. Over `&Array(Cell(Option(&(T, p))), n)` the same program is E0911.

## Root cause

A `&` lend is a store path when its pointee holds an `UnsafeCell`. `type_holds_unsafe_cell` and `unsafe_cell_payload_types` (`src/types/utils.yo`) looked in fields, payloads, tuples, arrays and a `Box`, and not in a slice's element or an `ArrayList`'s, which is behind the list's raw pointer.

## Fix

Both walks read the element of a slice and of an `ArrayList`, the one collection that carries an origin in its element. The question asked for the C interface, whether the cell is in the value's OWN storage (`inline_only`), is answered as before.
