# An overload trial that fails leaves its scopes open

**Severity:** S3 — A right program is refused.

**Status:** FIXED in v0.2.99. Found 2026-12-31 by a generated program. v0.2.97 refuses it too, with E0610.

**Program:**

```yo
taken :: (fn(comptime(x) : bool) -> comptime(bool))(x);
f :: (fn(comptime(n) : i32) -> comptime(i32))({
  mut(b) :: i32(0);
  mut(i) :: i32(0);
  while(comptime(i < i32(2)), i = (i + i32(1)), {
    mut(j) :: i32(0);
    while(comptime(j < i32(1)), j = (j + i32(1)), {
      b = (b + -cond(taken(cond(taken(n > i32(0)) => i32(1), true => i32(2)) == n) => i32(5), true => i32(6)));
    });
  });
  b
});
comptime_print(f(i32(1)));
```

**Output:**

```text
error: Failed to define variable "j":
note: Variable "j" is already defined here (variable shadowing is not allowed):
```

**Cause:** a prefix operator tries its overloads on a copy of the operand. The trial computes no compile-time call, so the
inner `taken(...)` is refused inside the operand. The error returns past the code that closes the scopes of the `cond`, and
they stay open. The end of the loop's body then closes one of them and not its own, and the next round finds `j`.

**Repair:** `undo_move_log` (`src/env.yo`), which puts back what a probe or a trial did, closes the scopes opened since the log.

Test: `tests/operand-scopes-while-compiling.test.yo`.
