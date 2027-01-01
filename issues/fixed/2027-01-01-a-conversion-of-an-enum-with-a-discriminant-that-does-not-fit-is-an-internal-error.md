# A conversion of an enum with a discriminant that does not fit the number type is an internal error

**Severity:** S2: a program that v0.2.98 compiles is refused, with a message about the compiler.

- Filed: 2027-01-01, found by the prover's third reader.
- Status: fixed in v0.2.99, before any release had it. v0.2.98 prints `1`.

```yo
{ println } :: import("std/fmt");
Level :: enum(Low = 1, High = 300);
code :: (fn(l : Level) -> u8)(u8(l));
main :: (fn() -> unit)(println(code(.Low)));
export(main);
```

```text
error[E1301]: internal compiler error: there is no C for the function yo_id_…: constant: the constant 300 of type u8
```

`i32(b)` of an enum with the discriminant 4294967296 is the same, and v0.2.98 gives 0 for that variant, as the conversion of an `i64` does. `--backend llvm` ends with E1510 and the same reason.

## Root cause

`_enum_to_number` (`src/evaluator/yir-build/builtins.yo`) gave each variant's arm the discriminant as a constant of the target type. C's own conversion at the store hid that until the printers began to refuse a constant that its type does not hold.

At compile time the same mistake stood alone: `u8(Level.High)` folded to the number 300 at type `u8`, so `comptime_assert(u8(Level.High) == u8(44))` failed in v0.2.98 as well.

## Fix

A discriminant is an `i64` (one above `i64.MAX` is E1102 at the declaration). Where the target type holds it, it stays a constant of that type. Where it does not, the arm converts the `i64` constant, so the result is what `u8(i64(e))` gives. The compile-time value takes the same reduction as any other constant (`apply_bounds`).

Tests: `tests/enum-wide-discriminant.test.yo`, the ends of every width and their neighbours to twelve number types, at run time and at compile time.
