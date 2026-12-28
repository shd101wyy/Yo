# An `ensures` of a body that is one expression is checked before the expression's temporary is dropped

**Severity:** S2
**Status:** FIXED 2026-12-28 on `v0296/drop-and-names`

On v0.2.94 and on the branch that joins v0.2.95.

```yo
{ println } :: import("std/fmt");
Plus :: struct(at : &mut i32, by : i32);
impl(
  Plus,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.at.* = (self.at.* + self.by);
    })
  )
);
by_of :: (fn(p : &Plus) -> i32)(p.by);
add :: (fn(a : &mut i32, ensures(a.* == i32(6))) -> (r : i32))(by_of(&Plus(at : &mut a.*, by : i32(6))));
main :: (fn() -> unit)({
  mut(x) := i32(0);
  n := add(&mut x);
  println(`${n} ${x}`);
});
export(main);
```

`ensures failed: (a.(*)) == i32(6)`, though the caller finds `6`. The other way round, a clause that holds only before the drop passes,
and the caller finds something else.

With a statement before the same tail (`{ b := a.*; println(b); by_of(&Plus(..)) }`), with that tail in an arm of a `cond`, and with
`return(by_of(..))`, the clause is checked after the drop.

## Cause

The body's value is bound before the clauses are checked (`_checked_exit`, `src/evaluator/builtins/contracts.yo`). A
body that is a block drops its temporaries at the block's end, inside that binding. A body that is one expression is
no block: its temporary belonged to the statements around it, and lived past the checks.

Related: `issues/fixed/2026-12-24-an-ensures-at-a-return-is-checked-before-the-bodys-drops-run.md`.

## Fix

A body that is one call with a call among its arguments is bound as a block of its own (`_as_checked_tail`). Only such
a body can make a temporary the exit's value does not own.

Regression test: "a body of one expression drops its temporary before the clause" in
`tests/contracts-exit-after-drops.test.yo`.
