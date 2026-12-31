# A `where` of one method gives its bound to the other methods of the impl

**Severity:** S3

`eq0` declares no bound for `T` and uses `==` on two values of type `T`. Alone it is E0634. Beside `eq1`, whose own `where` says
`T <: Eq(T)`, it is accepted:

```yo
Container :: (fn(comptime(T) : Type) -> comptime(Type))(struct(value : T));
impl(
  generic(T : Type),
  Container(T),
  eq1 : (fn(self : &Self, other : &T, where(T <: Eq(T))) -> bool)(self.value == other.*),
  eq0 : (fn(self : &Self, other : &T) -> bool)({
    self.value == other.*
  })
);
main :: (fn() -> unit)({
});
export(main);
```

```
check: e2.yo — evaluator OK
```

Without `eq1`: `error[E0634]: no bound of `T` provides `==` (`T` declares no bound)`.

No wrong program compiles for it: a call of `eq0` with a type that has no `Eq` is E0610 in the instance, and the caller is told of a line in
the library and not of its own type.

Found when `tests/fn.test.yo` had a `comptime_expect_error` for exactly this in a method that nothing calls. Its answer, "evaluated
successfully", was swallowed with the errors of the definition's trial, so the test was green. An expectation that nothing judges is an
error now (`src/evaluator/loans/expected.yo`), and the test's line is gone until this is fixed.

The root cause is not looked at. The bounds in force are kept in `g_active_where_trait_ids` (`src/expr-info.yo`).
