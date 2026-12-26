# An `ensures` of a body that is one expression is checked before the expression's temporary is dropped

**Severity:** S2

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

Not traced. The body is a single expression, so there is no block whose statement end drops the temporary before the check.
Related: `issues/fixed/2026-12-24-an-ensures-at-a-return-is-checked-before-the-bodys-drops-run.md`.
