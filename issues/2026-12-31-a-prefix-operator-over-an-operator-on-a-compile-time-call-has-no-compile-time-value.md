# A prefix operator over an operator on a compile-time call has no compile-time value

**Severity:** S2 — A right program is refused, or passes `yo check` and gives C that does not compile.

**Status:** OPEN. Found 2026-12-31 by a generated program. v0.2.97 has it too.

**Program:**

```yo
same :: (fn(comptime(x) : i32) -> comptime(i32))(x);
taken :: (fn(comptime(x) : bool) -> comptime(bool))(x);
a :: taken(!(same(i32(3)) == i32(4)));
b :: (fn(comptime(n) : i32) -> comptime(i32))(if(!(same(n) == i32(4)), i32(1), i32(2)));
c :: (fn(comptime(n) : i32) -> comptime(i32))(-(same(n) + i32(4)));
d :: (fn(comptime(n) : i32) -> comptime(i32))(-(n + (n + i32(1))));
comptime_assert(a);
comptime_assert(b(i32(3)) == i32(1));
comptime_assert(c(i32(3)) == i32(-7));
comptime_assert(d(i32(3)) == i32(-7));
```

**Output:** each line alone is refused. For `a`:

```text
error[E1101]: Parameter `x` is `comptime` and requires a compile-time argument, but the argument is a runtime value of type bool
```

`b` is "Function body is not evaluated correctly", and the value of `c` is unknown: `k :: c(i32(3));`
passes `yo check`, and a use of `k` in code that runs gives C with an undeclared identifier. In an `if` or a loop the form can also
be E0610, "No matching call found". `d` has no call, only an operator in the operand
of the operator, and is unknown too. One operator alone (`!(n == i32(4))`), or with the inner value bound to a name first
(`e :: (same(n) == i32(4)); !(e)`), is right.

**Cause (from reading the code):** `!` and prefix `-` pick between a compile-time and a run-time function by a trial of the
operand. The trial does not make the call of `same`, nor the one of an inner
operator: its value is unknown, and still a compile-time one. The infix
operator on that unknown gives a run-time-only unknown (`_call_result_unknown` in the operator arm of
`src/evaluator/calls/function.yo`), so the trial picks the run-time function.

**Repair:** an infix operator whose compile-time overload is chosen, and whose operands are all compile-time values, known or
not, gives an unknown of compile time in a trial.
