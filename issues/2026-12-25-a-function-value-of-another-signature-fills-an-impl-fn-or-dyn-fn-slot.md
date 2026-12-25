# A function value of another signature fills an `Impl(Fn(...))` or `Dyn(Fn(...))` slot

**Severity:** S1: `yo check` accepts a type error and the program runs. A named `fn(x : u8) -> i32` passed at
`f : Impl(Fn(x : i32) -> i32)` is called with an `i32`, which the callee reads truncated.

- Filed: 2026-12-25, found by the twin table of `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`
  (`issues/fixed/`): its rows for a callable slot are accepted for the hand-written non-generic parameter too, so this is not
  about generics.
- Found on a compiler built from `develop` at 0cbb50aaa5 (after v0.2.93).

## Reproducer

```yo
{ println } :: import("std/fmt");
low :: (fn(x : u8) -> i32)(i32(x));
ap :: (fn(f : Impl(Fn(x : i32) -> i32)) -> i32)(f(i32(300)));
main :: (fn() -> unit)({
  println(&ap(low));
});
export(main);
```

It compiles and prints `44`. Expected: E0601 at `low`, as for a function-typed slot (`f : (fn(x : i32) -> i32)`):

```text
error[E0601]: Incompatible types:
- Expected: fn(x : i32) -> i32
- Given   : fn(x : u8) -> i32
```

## The family

| The value | The slot | Verdict |
| --- | --- | --- |
| a named `fn(x : u8) -> i32` | `Impl(Fn(x : i32) -> i32)` | runs, prints `44` for `300` |
| a named `fn(x : bool) -> i32` | `Impl(Fn(x : i32) -> i32)` | runs |
| a named `fn(x : i32) -> u8` | `Impl(Fn(x : i32) -> i32)` | runs |
| `dyn(&k)`, `k : Impl(Fn(x : f64) -> i64)` | `&Dyn(Fn(x : i64) -> i64)` | runs, the integer converted by C |
| `dyn(&k)`, `k : Impl(Fn(m : &Feet) -> i32)` | `&Dyn(Fn(m : &Meters) -> i32)` | accepted by `check`, then invalid C |
| a named `fn(m : &Feet) -> i32` | `Impl(Fn(m : &Meters) -> i32)` | accepted by `check`, then invalid C |
| a closure literal `(m : &Feet) => …` | `Impl(Fn(m : &Meters) -> i32)` | the annotation is ignored |
| a named `fn(m : &mut Big) -> i32` | `Impl(Fn(m : &Big) -> i32)` | E0601 (the modes are compared) |

A closure value typed `Impl(Fn(x : u8) -> i32)` at `Impl(Fn(x : i32) -> i32)` is E0601: the synthesizer compares two `Fn`
traits there. A function item has no trait, and a `Dyn` slot's traits are not compared with the closure's.

## Root cause (not traced to the end)

`function_value_slot_mismatch` (`src/evaluator/trait-checking.yo`) compares the parameter MODES of any two signatures, and
the whole signature only when the slot is a `fn(...)` type (`is_function_type(expected)`). An `Impl(Fn(...))` slot carries its
signature in a trait, so the last step returns without comparing. `_fv_check_arguments` (`src/evaluator/calls/function.yo`)
and Step 8 of `check_if_function_parameter_matches_argument` (`calls/helper.yo`) both leave a callable slot to that function.
For `dyn(&k)` the place is `src/evaluator/values/dyn.yo`.

## Test

`comptime_expect_error` for each accepted row, naming E0601, beside the same call with a function of the slot's signature.
