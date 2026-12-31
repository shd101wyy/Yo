# A generic array parameter with no other argument takes a constant that does not fit

**Severity:** S2: a number that does not fit its type is accepted without a diagnostic.

```yo ignore
BIG :: [1, 3000000000];
u_num :: (fn(generic(A : Type), x : Array(A, usize(2))) -> usize)(size_of(A));
main :: (fn() -> unit)({
  _ := u_num(BIG);
});
```

`yo check` accepts it, with `A` = `i32` or left untyped; batch 8 (2026-12-28) accepts it too, so it is older than
the range check of 2026-12-28. The other routes say "does not fit in i32" (E1102): a method with the same
parameter, a `generic(T)` with `x : T`, a later `s : A`, and `comptime(A) : Type`.

## Root cause

Not found. A free function whose only binder is solved from the array itself does not pass through the range
check of `check_argument_for_parameter` (`src/evaluator/calls/helper.yo`).

## Test

Add `comptime_expect_error(u_num(BIG), "does not fit in i32");` to
`tests/argument-at-a-solved-parameter-type.test.yo` with the fix.

## Fixed (v0.2.98)

The binder inside `Array(A, usize(2))` was solved as `comptime_int`, the constant's own element type, so no number was ever compared with a run-time type. `_funcval_bind_foralls` reads the constant arrays and tuples last: such a binder takes the type another argument gives it, and `i32` where none does. Every number is then judged at that type (E1102). Tests: `tests/argument-at-a-solved-parameter-type.test.yo`.
