# A loop on a literal compile-time condition keeps its first iteration's constants

**Severity:** S1 — a wrong program with no diagnostic: a loop that ends at compile time runs forever.

- Filed 2026-12-24 by the `control` lane of the lowered form.
- Status: fixed on `v0294/unrolled-step`, test `tests/unrolled-loop-exits.test.yo`. Seen with a develop stage 1 of
  2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(i) :: 0;
  while(comptime(true), i = (i + 1), {
    println("a");
    if(i == 2, {
      break;
    });
    println("b");
  });
  println("end");
});
export(main);
```

It prints `a`, `b` without end. Expected: `a`, `b`, `a`, `b`, `a`, `end`.

In a compile-time function the same loop is refused, with a message about something else: `Function body is not evaluated
correctly. Expected to return(a compile-time known value.)`.

## Cause

`evaluate_while` (`src/evaluator/exprs/while.yo`) treated a literal `true` under `comptime(...)` apart: when the first
iteration does not leave and the body holds a `break` or a `return` somewhere, the loop was emitted as a run-time loop.
Its body was evaluated once, so `i == 2` was decided with `i` 0, and the arm with the `break` was left out.

## Fix

A literal condition is unrolled like any other. A body with no `break` or `return` at all is still refused at once, and
one whose exits depend on run-time values meets the iteration limit, whose message says to write `while(true, ...)`.
