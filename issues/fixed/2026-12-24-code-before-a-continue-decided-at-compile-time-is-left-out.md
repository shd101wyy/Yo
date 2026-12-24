# Code before a `continue` decided at compile time is left out

**Severity:** S1 — a wrong program with no diagnostic: an iteration's statements are missing.

- Filed 2026-12-24 by the `control` lane of the lowered form.
- Status: fixed on `v0294/unrolled-step`, test `tests/unrolled-loop-exits.test.yo`. Seen with a develop stage 1 of
  2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(i) :: 0;
  while(comptime(i < 3), i = (i + 1), {
    println("a");
    if(i == 0, {
      continue;
    });
    println("b");
  });
});
export(main);
```

It prints `a`, `b`, `a`, `b`. Expected: `a`, `a`, `b`, `a`, `b`.

With `break` for `continue` and `i == 1` for the test, the C does not compile (`'break' statement not in loop or switch
statement`).

## Cause

A first iteration that every path leaves by `continue` took the path of a loop evaluated in place: `evaluate_while`
(`src/evaluator/exprs/while.yo`) evaluated the same nodes again with the next constants, and the unrolling began with the
second iteration. The first one's `println` was evaluated and never recorded.

## Fix

Whether an iteration has code that runs is asked before its control flow is looked at. A copy that every path leaves by
`break` or `return` is the last one.
