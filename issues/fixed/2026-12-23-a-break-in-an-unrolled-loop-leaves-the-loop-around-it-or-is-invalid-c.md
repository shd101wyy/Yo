# A `break` in an unrolled loop leaves the loop around it, or is invalid C

**Severity:** S1 — a wrong program with no diagnostic, and a double drop; with nothing around the loop, invalid C.

- Filed 2026-12-23 by the `control` lane of the lowered form.
- Status: fixed on `v0294/unrolled-step`, test `tests/unrolled-loop-exits.test.yo`. Seen with a develop stage 1 of
  2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
f :: (fn(c : bool) -> unit)({
  mut(i) :: i32(0);
  while(comptime(i < i32(3)), i = (i + i32(1)), {
    if(c, {
      break;
    });
    println("body");
  });
  println("end");
});
main :: (fn() -> unit)(f(true));
export(main);
```

```text
error: 'break' statement not in loop or switch statement
```

Expected: `end`.

With something around it in C, the `break` compiles and leaves that instead:

- Inside a run-time loop, the `break` left the run-time loop.
- Inside a `match` (a C `switch`), it left the `switch` alone, and the remaining copies ran. The value the arm had moved
  was dropped again at the end of the function (`sink 1`, `drop 1`, `copy`, `after`, `drop 1`):

```yo
f :: (fn(k : i32) -> unit)({
  d := D(n : k);
  mut(i) :: 0;
  while(comptime(i < 3), i = (i + 1), {
    println("copy");
    match(
      Option(i32).Some(k),
      .Some(x) => if(x == i32(i), {
        sink(d);
        break;
      }),
      .None => ()
    );
  });
  println("after");
});
```

## Cause

`generate_while_loop` (`src/codegen/exprs/while-loop.yo`) printed the copies of an unrolled body one after another with
no C loop around them and set neither `current_loop_label` nor `current_continue_label`. A `break` or a `continue` in a
copy was therefore printed as the C keyword of whatever encloses it.

`evaluate_while` (`src/evaluator/exprs/while.yo`) threw away the move states a copy's `break` and `continue` recorded, so
a value moved on one way out and not on another was accepted.

## Fix

Each copy has its own targets, reached by `goto`: `break` goes past the last copy, `continue` to the end of its own copy.
The ways out are joined by `check_loop_flow`, as a run-time loop's are, so the program above is E0907.
