# `checked_div` and the rest of the division family panic when both operands are `T.MIN`

**Severity:** S2 — a function that promises an `Option` ends the process instead

**Status:** fixed in v0.2.98. Found 2026-12-30 by a generated program (`scripts/backend-programs.py`).

`T.MIN / T.MIN` is 1. The guard for the one quotient that does not fit, `T.MIN / -1`, was written
`self == T.MIN && rhs < 0 && 0 - rhs == 1`, and `0 - T.MIN` itself overflows.

It is in seven functions of `std/prelude.yo`: `checked_div`, `checked_rem`, `wrapping_div`, `wrapping_rem`,
`saturating_div`, `checked_div_euclid` and `checked_rem_euclid`.

## Reproduce

```yo
{ println } :: import("std/fmt");
_m :: (fn(x : i32) -> i32)(x);
main :: (fn() -> unit)({
  a := _m(i32.MIN);
  println(a.checked_div(a).unwrap_or(i32(0)));
});
export(main);
```

```text
integer subtraction overflow (at std/prelude.yo:5413:84)
```

## The fix

The guard asks `rhs + 1 == 0`. `rhs < 0` stands before it, so the sum always fits.

Test: `tests/int-checked-arithmetic.test.yo`, "the division family is total over every pair of i8", which compares every
pair of `i8` with the same division in `i32`.
