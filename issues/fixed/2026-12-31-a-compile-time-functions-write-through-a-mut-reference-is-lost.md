# A write of a compile-time function through a `&mut` parameter is lost

**Severity:** S1 — A wrong value without a diagnostic.

**Status:** fixed in v0.2.98. Found 2026-12-31 with the released v0.2.97, beside
`issues/fixed/2026-12-31-a-match-on-a-known-value-runs-the-compile-time-writes-of-the-arms-it-does-not-take.md`.

**Program:**

```yo
set :: (fn(comptime(a) : &mut i32, comptime(v) : i32) -> comptime(unit))({
  a.* = v;
});
f :: (fn(comptime(k) : i32) -> comptime(i32))({
  mut(v) :: i32(2);
  set(&mut v, k);
  v
});
comptime_print(f(i32(9)));
```

**Output:** `yo check` accepts it and prints `2`. At module level, `mut(top) :: i32(2); set(&mut top, i32(9));` leaves
`top` at 2 too.

**Expected:** 9, or an error where the reference is made. A local borrow in a compile-time body is refused already
(E1104, "read and assign the compile-time variable directly").

With `set :: (fn(a : &mut i32, v : i32) -> unit)`, a function of the program, the call in `f` is refused, with the
uncoded "Function body is not evaluated correctly".

**Cause:** a compile-time call binds a `&mut T` parameter as a variable of the callee that starts with the value of the place it was lent. `a.* = v` wrote
no variable at all: the path of the place is `a` alone, and only a path of two or more steps was written. What the parameter held at the end went nowhere.

**Repair:** `write_compile_time_place` (`src/evaluator/values/compile-time-place.yo`) takes a path of one step too, and when the call ends the value of each
`&mut T` parameter goes back to the place that the call lent (`write_back_lent_arguments`), by the same function, so a `match` arm that is not taken undoes it.

Tests: `tests/comptime-writes.test.yo`.
