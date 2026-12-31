# A `comptime_fn(f)` call's result is typed `comptime_int`, not `f`'s declared return type

**Severity:** S2 — an invalid program is accepted: the `i32` result of a `comptime_fn` call coerces into a `u8` where an `i32` constant is rejected.

**Status: FIXED** (v0.2.99; found 2026-10-01).

## Repair

`create_comptime_function_type` (`src/evaluator/ctfe/ctfe-analysis.yo`) wrote `comptime_int` for every integer result, `comptime_float` for a float. The compile-time version keeps the declared type now, as `fn(...) -> comptime(i32)` does.

The same fault refused bodies: the parameters keep their type in the analysis, so `return(a)` of an `i32`, or a `cond` with one arm of `i32` and `recur(...)` in the other, was E0601 there. The analysis swallows its errors, so `comptime_fn` said that the body cannot be evaluated; or, when the function was a helper of the one converted, the call had no value: `comptime_assert(r == 5)` passed for `r = 479001600`, and any other use of `r` gave an undeclared C name.

Tests: `tests/comptime-fn-nested.test.yo` (the last two `comptime_fn` tests), `tests/fn.test.yo` ("Test 'recur'").

## Reproducer

```yo
factorial :: (fn(x : i32) -> i32)(
  cond(
    (x <= i32(1)) => i32(1),
    true => (x * recur(x - i32(1)))
  )
);
comptime_factorial :: comptime_fn(factorial);
result :: comptime_factorial(i32(5));

main :: (fn() -> unit)({
  (y : u8) = result;
});
export(main);
```

`yo check` (0.2.47): `evaluator OK`. Expected: `error[E0601]: Incompatible
types`, which is what the same assignment from `k :: i32(120);` reports.

`yo lsp` hover on `result` agrees with the evaluator:

```
comptime(result)
: comptime_int
= 120
```

The original README code image (an IDE screenshot from an older compiler)
showed `: i32` for the same hover, so this looks like a regression.

## Where to look

`evaluate_comptime_fn` (`src/evaluator/builtins/comptime_fn.yo:44`) and the
call path for the function value it returns: the folded value keeps the
literal's `comptime_int` type instead of being converted to the callee's
declared return type.

## Fix plan

Type the folded result with the callee's declared return type (a
`comptime(i32)` value of 120), so the reproducer reports E0601 and the hover
shows `: i32`. Add a `comptime_expect_error` test for the `u8` assignment and
a positive test that the `i32` result flows into an `i32` slot.
