# A compile-time loop that has a `continue` runs its step once more after a `break`

**Severity:** S1 — silently wrong results: an accepted program computes a wrong value. No memory is unsafe.

**Status:** FIXED in v0.2.98. Found 2026-12-31 while
`issues/fixed/2026-12-31-a-match-on-a-known-value-runs-the-compile-time-writes-of-the-arms-it-does-not-take.md` was
tested; the released v0.2.97 has it.

**Program:** v0.2.97 prints `3`; `2` is right.

```yo
{ println } :: import("std/fmt");
stops_at_two :: (fn() -> comptime(i32))({
  mut(i) :: i32(0);
  while(comptime(i < i32(9)), i = (i + i32(1)), {
    if(i == i32(1), {
      continue;
    });
    if(i == i32(2), {
      break;
    });
  });
  i
});
main :: (fn() -> unit)({
  println(stops_at_two());
});
export(main);
```

**Cause:** when the body of a loop ends in `break` or `return` and has a `continue`, `evaluate_while` evaluates the step
so that the C has it after the `continue` label
(`issues/fixed/2026-12-18-a-while-step-is-dropped-when-the-body-ends-in-return.md`). For a loop that is executed while
compiling, that evaluation is the step itself: it ran after the `break`.

**Repair:** only a loop that is emitted evaluates the step there (`src/evaluator/exprs/while.yo`).

Test: `tests/known-match-arms.test.yo`, "the arm that is taken leaves the function or the loop".
