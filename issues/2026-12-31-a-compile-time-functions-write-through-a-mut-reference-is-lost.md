# A write of a compile-time function through a `&mut` parameter is lost

**Severity:** S1 — A wrong value without a diagnostic.

**Status:** OPEN. Found 2026-12-31 with the released v0.2.97, beside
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

**Cause:** not looked for.
