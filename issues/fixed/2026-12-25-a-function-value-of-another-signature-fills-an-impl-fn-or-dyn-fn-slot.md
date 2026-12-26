# A function value of another signature fills an `Impl(Fn(...))` or `Dyn(Fn(...))` slot

**Severity:** S1: `yo check` accepts a type error and the program runs. A named `fn(x : u8) -> i32` passed at
`f : Impl(Fn(x : i32) -> i32)` is called with an `i32`, which the callee reads truncated.

- Filed: 2026-12-25, found by the twin table of `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type`
  (`issues/fixed/`): its rows for a callable slot are accepted for the hand-written non-generic parameter too, so this is not
  about generics.
- Found on a compiler built from `develop` at 0cbb50aaa5 (after v0.2.93). Fixed the same day (v0.2.95).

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

It compiled and printed `44`. Now it is E0601 at `low`, as for a function-typed slot (`f : (fn(x : i32) -> i32)`):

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
| a closure literal `(x : u8) => i32(x)` | `Impl(Fn(x : i32) -> i32)` | runs, the annotation ignored: `x` is an `i32` |
| a closure literal `(m : &Feet) => m.v` | `Impl(Fn(m : &Meters) -> i32)` | runs, the annotation ignored |
| a closure literal `(m : &mut Meters) => …` | `Impl(Fn(m : &Meters) -> i32)` | runs, the annotation ignored |
| an impl member literal `(self : Self) -> …` or `(self : &u8) -> …` | a trait's `fn(self : &Self) -> i32` | runs, the annotation ignored: `self` is a `&Self` |
| a named `fn(m : &mut Big) -> i32` | `Impl(Fn(m : &Big) -> i32)` | E0601 (the modes are compared) |

A closure value typed `Impl(Fn(x : u8) -> i32)` at `Impl(Fn(x : i32) -> i32)` is E0601: the synthesizer compares two `Fn`
traits there. A function item has no trait, and a `Dyn` slot's traits are not compared with the closure's.

## Root cause

1. `function_value_slot_mismatch` (`src/evaluator/trait-checking.yo`) compared the parameter MODES of any two signatures, and
   the whole signature only when the slot is a `fn(...)` type (`is_function_type(expected)`). An `Impl(Fn(...))` or
   `Dyn(Fn(...))` slot carries its signature in a trait, so the last step returned without comparing. `_fv_check_arguments`
   (`src/evaluator/calls/function.yo`), Step 8 of `check_if_function_parameter_matches_argument` (`calls/helper.yo`) and the
   `dyn(...)` conversion all leave a callable slot to that function.
2. A closure literal is typed by its slot (`evaluate_anonymous_function_implementation`,
   `src/evaluator/values/anonymous-function.yo`), and nothing read the parameter type it writes.

## Fix

- `function_value_slot_mismatch` compares the slot's signature with the function's or the closure's own
  (`_signature_func_of`) by `are_types_compatible`, when both are concrete.
- `_check_annotation_at_slot` compares the type a function literal writes for a parameter with the slot's: E0601 at the
  annotation, when both are concrete.

## What had to change

`tests/dyn.test.yo` wrote `(self : Self) -> …` for two members whose trait lends `self : &Self`; they write `&Self` now. Nothing
in `std` or `src`.

## Test

`tests/function-value-at-an-fn-slot.test.yo`: each row above, a method's slot and a slot over a type variable, beside the same
calls with a function of the slot's signature.
