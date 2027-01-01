# `check_odd` says that -3 is not odd

**Severity:** S2: a function of std gives a wrong answer for every negative odd number. `Odd(T)` states the same wrong predicate.

**Fixed:** v0.2.100. Test: `tests/spec/refine-types.test.yo`, "Even / Odd gates partition the integers".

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

## Fix

`(x % 2) != 0`, in `Odd` and in `check_odd`. The other families of the file compare with a bound or ask `(x % 2) == 0`, which holds for both signs. The prover assumed nothing false: the gate tested the predicate that `Odd` states, and the predicate alone was too strict.
