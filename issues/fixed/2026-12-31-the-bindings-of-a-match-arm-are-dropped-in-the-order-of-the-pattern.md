# The bindings of a consuming `match` arm are dropped in the order of the pattern

**Severity:** S3 (an order of destructors that differs from every other scope's)

**Found:** 2026-12-31, with programs that print each destructor. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
D :: struct(n : i32);
impl(
  D,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      n := self.n;
      println(`drop ${n}`);
    })
  )
);
Duo :: enum(None2, Two(a : D, b : D));
main :: (fn() -> unit)({
  d := Duo.Two(D(n : i32(1)), D(n : i32(2)));
  match(d, .Two(a, b) => println(`${a.n + b.n}`), .None2 => ());
});
export(main);
```

It printed `drop 1`, then `drop 2`. The locals of a block, the parameters of a
function and the names of a destructuring go the last one first, and so do the
bindings of an arm that a `return` leaves.

## Cause and repair

`_drop_owned_at_arm_end` (`src/evaluator/exprs/match.yo`) put the drops on the
arm's body in the order of the pattern. It walks the bindings from the last to
the first now. The parts that an arm leaves unbound are still dropped as the
fields of a value are, the first one first.

**Tests:** `tests/exit-drop-order.test.yo`, the last test.
