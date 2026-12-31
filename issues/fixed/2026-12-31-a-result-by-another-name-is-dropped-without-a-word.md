# A `Result` made by another name of the constructor is dropped without a word

**Severity:** S1: the rule that a `Result` is used (E0617) is skipped, so an error is lost.
**Status:** fixed in v0.2.99. The released v0.2.97 has it.

```yo
R :: Result;
half :: (fn(n : i32) -> R(i32, i32))(if((n % i32(2)) == i32(0), .Ok(n / i32(2)), .Err(n)));
main :: (fn() -> unit)({
  half(i32(3));
});
export(main);
```

`yo check` accepts it. With `Result(i32, i32)` it is E0617, "This statement drops a Result: its value is never used."
`try(half(n))` on the same function was refused:

```text
error[E0934]: `try(...)` takes a `Result(T, E)` or an `Option(T)`, and this operand is a `R(i32, i32)`.
```

An instance has one name for the whole program, the one of the call that made it first, so `Result(i32, i32)` written elsewhere after
`R(i32, i32)` had the same two faults.

## Root cause

`_must_use_kind` (`src/evaluator/exprs/begin.yo`) and `_shape_of` (`src/evaluator/builtins/try.yo`) tell a `Result` by the name that
`type_to_string` shows, and `evaluate_comptime_fn_call` took that name from the callee's text.

## Fix

The prelude's constructors give their own name whatever the callee is called (`_marked_constructor_name`,
`src/evaluator/calls/comptime-fn.yo`), as for `Box`
(`issues/fixed/2026-12-31-another-name-of-box-gives-a-type-whose-star-never-ends.md`).

## Test

`tests/constructor-other-names.test.yo`.
