# A `match` over a lent field of a temporary drops the temporary before the arm runs

**Severity:** S3 (a `Drop` with an effect runs too early; no freed memory is read, since the arm reads a copy of the field)

**Status:** open. Only the C emitter that walks the tree does it. `YO_EMIT_VIA=yir` has the right order.

```yo
{ println } :: import("std/fmt");
D :: struct(n : i32);
impl(D, Drop(drop : (fn(self : &mut Self) -> unit)(println("dropped"))));
one :: (fn() -> D)(D(n : i32(7)));
main :: (fn() -> unit)({
  match(&one().n, k => println(k));
});
export(main);
```

`yo compile` (v0.2.96, and the tree at abd3a82742) gives a program that prints `dropped`, then `7`. With `YO_EMIT_VIA=yir` it prints
`7`, then `dropped`. `match(&one(), d => println(&d.n))` prints `7`, then `dropped`, with both, and so does `println(&one().n)`: the
lent value lives to the end of the `match` or the statement.

A field with a type that is not `Copy` does not get this far: it is refused
(`2026-10-31-a-borrowed-match-scrutinee-of-a-call-results-move-only-field-is-a-false-e0901.md`), so nothing is read after it was freed.

## Repair

The old emitter is deleted in v0.2.99 (`plans/ROADMAP.md`). The lowered body is what the borrow checkers judge, and it is right.
When the C is printed from it by default, add the program as a test and close this.
