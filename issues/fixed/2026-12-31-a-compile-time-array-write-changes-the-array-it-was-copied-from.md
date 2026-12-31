# A compile-time write of an array element changes the array it was copied from

**Severity:** S1 (silent miscompile): a constant of the program has another value.

**Status:** fixed in v0.2.98.

Found 2026-12-31 with v0.2.97.

```yo
{ println } :: import("std/fmt");
A2 :: Array(i32, usize(2));
K :: A2(i32(1), i32(2));
first :: (fn(comptime(n) : i32) -> comptime(i32))({
  (comptime(mut(ys)) : A2) = K;
  ys(usize(0)) = n;
  ys(usize(0))
});
main :: (fn() -> unit)({
  println(first(i32(77)));
  println(K(usize(0)));
});
export(main);
```

It prints 77 twice: the constant `K` was written. So was a variable that `ys` was copied from, an array inside a struct, a tuple or an array, and a
copy taken before the write (`(comptime(before) : A2) = xs; xs(usize(0)) = i32(1);`). `mut(ys) :: K` was right.

## Root cause

An element is written in place, in the cell that holds the array's values. A `::` and a `:=` binding copy the value they are given, so its cell is
theirs. A binding with a type (`(comptime(ys) : A2) = v`) and an assignment (`ys = v`, `r.xs = v`) kept the cell of `v`.

## Repair

Every compile-time store keeps a copy (`compile_time_value_to_keep`, `src/evaluator/values/compile-time-place.yo`).

Tests: `tests/comptime-writes.test.yo`.
