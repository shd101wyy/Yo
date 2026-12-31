# A closure written with its type leaks the arguments it is given by value

**Severity:** S2 (a leak at each call, and right programs refused)

**Found:** 2026-12-31, by the loan-facts pass alone, which had no verdict on a body that calls such a closure.
**Fixed:** in the pull request that adds this file.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
main :: (fn() -> unit)({
  C :: Impl(Fn(y : String) -> usize);
  cl := C({
    y.len()
  });
  println(&cl(String.from("abcd")));
});
export(main);
```

`yo check` accepts it, and under `--sanitize address` the program ends with

```text
Direct leak of 4 byte(s) in 1 object(s) allocated from:
```

With `C :: Impl(Fn(y : String) -> String)` and the body `{ y }` it was E0913 ("Cannot move `y` out of the closure: it
is captured implicitly"), and with `C :: Impl(Fn(y : &i32) -> i32)` and the body `(y.* + i32(1))` it was E0621 ("`y` has
type `i32`, a value").

## Cause

`C(body)` had an evaluation of its own (`calls/closure-type.yo`) beside the one of the literal `(y) => body`. It dates
from the time when a parameter was lent unless it said `own`: it gave the closure a `&T` slot for each parameter of
type `T`, and the body a variable that owns nothing, of the type behind the slot's reference. So nothing freed a value,
and a `&T` was no reference. The caller's body was lowered with the slot `&i32` against the trait's `i32`, "two types
of different shapes", and the pass had no verdict on it.

## Repair

`C(body)` is evaluated as the literal `(y) => body` checked against `C`, under the id of the call
(`evaluate_closure_of_type`). The second evaluation is gone.

Test: "Test ClosureType parameters have the modes of the type" in `tests/closure.test.yo`.
