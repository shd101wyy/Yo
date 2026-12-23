# `derive(T, Ord(T), Eq(T))` is rejected, `derive(T, Eq(T), Ord(T))` is accepted

**Severity:** S3 — a valid derive list depends on its order, and the error names no trait

**Found**: 2026-12-23, compiling the examples of `docs/en-US/DERIVE_TRAITS.md`.
Checked with a stage 1 of develop `77d92f9f73`.

```yo
Point :: struct(x : i32);
derive(Point, Ord(Point), Eq(Point));
main :: (fn() -> unit)({});
export(main);
```

```
error[E0602]: derive on "Point" failed: Type "Point" does not implement required constraint "(== : fn(lhs : &Self, rhs : &Point) -> bool, != : fn(lhs : &Self, rhs : &Point) -> bool)" from trait ""'s where clause.
  --> auto-generated://
```

**Cause**: the traits of one `derive` are expanded and registered from left to
right, and `Ord`'s supertrait `Eq` is looked up before the `Eq` of the same list
exists. `impl` registration is otherwise independent of the order within a
module.

**Fix**: register every impl of one `derive` before the `where` clauses are
checked, or expand the list in supertrait order. The message should also name
the trait (`""` today) and point at the derive.

**Test**: both orders in `tests/derive.test.yo`.
