# A `downcast` through a `&Dyn` forgets the origin in a cell

**Severity:** S1: a read of freed memory in a program without `unsafe`. In v0.2.99 as well.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 by a second reading of the loan-facts pass.

```yo ignore
E :: struct(c : Cell(Option(&i32)));
put :: (fn(d : &Dyn(Tr), y : &i32) -> unit)(
  match(downcast(d, E), .Some(h) => h.c.set(.Some(y)), .None => ())
);
// main
v := E(c : Cell(Option(&i32)).new(.None));
{
  y := Box.new(i32(7));
  put(dyn(&v), &y.*);
};
v.go(); // reads `y.*`, which is freed
```

```text
ERROR: AddressSanitizer: heap-use-after-free
READ of size 4
```

## Root cause

A type id has no origin in it, so `downcast(d, V)` cannot say which origins the value behind the `Dyn` has. `dyn(&v)`
asks that what is in a cell of `v` is `static`, for the type `&Dyn(Tr)` cannot say what comes to be there later. `_downcast`
(`loans/derive.yo`) asked the same of the view it gives only where that is a `&mut V`. A `&V` writes a cell too, so a short
borrow went in through the view and nothing tied it to `v`.

The same view came out of a generic function, out of a function's result, out of a list of `&Dyn`, and through a `Dyn` of
another trait of `V`; the cell could be a `RefCell`, in a `Box`, in an enum or in a field of a field. A `Box(Dyn)`, `Rc(Dyn)`,
`Arc(Dyn)` and a `Weak` were sound: what they own is `Escapable` (E0909), so it holds nothing that ends.

## Fix

Each position of `V` that is in a cell, or in what may hide one (`can_be_filled`), has to be `static` behind a `&V` as well.
A borrow of `V` in no cell can be read through the view as before, also one behind a `&mut`, which a `&` does not write
through.

Tests: `tests/origins/unsound/dyn-ref-downcast-cell-*.yo`; `dyn-ref-downcast-cell-pos` and `dyn-downcast-pos` stay accepted.
