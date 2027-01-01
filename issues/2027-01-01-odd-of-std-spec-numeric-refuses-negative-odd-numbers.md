# `check_odd` says that -3 is not odd

**Severity:** S2: a function of std gives a wrong answer for every negative odd number. `Odd(T)` states the same wrong predicate.

Found on 2027-01-01 in the sweep of the manual for v0.3.0, with the std of that base.

```yo
{ println } :: import("std/fmt");
{ check_odd } :: import("std/spec/numeric");
main :: (fn() -> unit)({
  n := i32(-3);
  println(match(check_odd(&n), .Some(_) => "odd", .None => "not odd"));
});
export(main);
```

It prints `not odd`. The documentation of `Odd(T)` says "not divisible by two".

## Cause

`std/spec/numeric.yo` tests `(x % 2) == 1`. The remainder has the sign of the left operand, so it is `-1` for `-3`.

## Direction

`(x % 2) != 0`, in `Odd` and in `check_odd`. `docs/en-US/FORMAL_VERIFICATION.md` ("Refinement types") and its twin say what holds today and change with
it.
