# After a compile-time write of a field of a field, the inner value is unknown

**Severity:** S2 — A right program is refused, with an internal compiler error when the program runs it.

**Status:** fixed in v0.2.98. Found 2026-12-31 with the released v0.2.97.

**Program:**

```yo
P :: struct(x : i32, y : i32);
Q :: struct(p : P, n : i32);
f :: (fn(comptime(k) : i32) -> comptime(i32))({
  mut(q) :: Q(p : P(x : i32(1), y : i32(2)), n : i32(0));
  q.p.y = k;
  q.p.x + q.p.y
});
comptime_print(f(i32(9)));
```

**Output:** `yo check` accepts it and prints `<unknown: i32>`. Used as a value of a program,
`r :: f(i32(9)); println(r);`, it is E1301, "Failed to transpile part of main's body".

**Expected:** 10. The write of a field, `q.n = k`, and of an element of a field, `q.xs(usize(0)) = k`, are right.

**Cause:** the write in `src/evaluator/exprs/assignment.yo` read two steps of the path: `q.p.y = k` stored `k` as `q.p`. `xs(i).y = k` had no path at all, and the write
was dropped without a word.

**Repair:** `write_compile_time_place` (`src/evaluator/values/compile-time-place.yo`) follows the whole path, from a variable or from an element.

Tests: `tests/comptime-writes.test.yo`.
