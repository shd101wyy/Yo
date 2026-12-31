# A `return` in the picked arm of a `match` on a known value is dropped

**Severity:** S1 (wrong result, no diagnostic)

**Found:** 2026-12-31, by a generator of random run-time programs whose answers
a Python model gives. Where the value of the `match` is used
(`y := match(i32(3), i32(3) => return(i32(5)), _ => i32(7));`) v0.2.97 has it
too; as a statement, below, only the unreleased batch of v0.2.98 had it, since
the arms that are not taken no longer count there.

```yo
{ println } :: import("std/fmt");
f :: (fn() -> i32)({
  match(i32(3), i32(3) => return(i32(5)), _ => ());
  i32(4)
});
main :: (fn() -> unit)({
  println(`${f()}`); // 5
});
export(main);
```

It printed 4: the `match` was not in the C at all. `return(say(i32(5)))`, a
value known only at run time, was right, and so were `break` and `continue`.

## Cause

`evaluate_match` gives a `match` on a known value the value of the picked arm.
The value of a `return` arm is the one it returns, so a `return` of a constant
made the whole `match` that constant. As a statement such a `match` counted as
one without an effect, so a body that ends in a constant became that constant
too; what runs after the `match` kept it.

## Repair

A `match` whose picked arm leaves runs, in code that runs: it has no
compile-time value (`picked_arm_leaves`, `src/evaluator/exprs/match.yo`). Test:
`tests/match-picked-arm-leaves.test.yo`: a `return`, a `break` and a `continue`
in a function, a loop, a closure, a task and a generator, with the known value
from a literal, a `::` constant and a `comptime` parameter.
