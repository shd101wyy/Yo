# A `match` whose scrutinee is known and holds a string takes a later arm

**Severity:** S1 (silent miscompile): the program compiles and runs, and the wrong arm is taken.

**Status:** fixed in v0.2.98.

Found 2026-12-31 with a generator of nested patterns whose answers are computed outside the compiler. v0.2.97 has it, with either printer.

```yo
{ println } :: import("std/fmt");
f :: (fn() -> i32)(match(Option(&str).Some("bc"), .Some("bc") => i32(1), _ => i32(2)));
main :: (fn() -> unit)({
  println(f());
});
export(main);
```

It prints 2. The same for a string in a tuple, a struct or an enum of the program, for a module constant that holds one, and in code that runs
at compile time. Without a last `_` arm the program is right, and so is a string that is known only at run time.

The same without a string, for a value that is built at the `match` with a part that the program computes:
`match(Option(i32).Some(f()), .Some(i32(0)) => i32(1), _ => i32(2))` is 2 also where `f()` is 0. The variant is known
while compiling, and the test of the payload is not.

## Root cause

A scrutinee whose value is known picks its arm while the `match` is evaluated. A constant pattern is a test `x == c`, and `==` on two `str` is a
function that the evaluator does not run, so the test has no value: `match_value` (`src/evaluator/exprs/pattern-compile.yo`) answers "undecided".
The loop over the arms in `src/evaluator/exprs/match.yo` took "undecided" for "does not match" and went on to the next arm.

## Repair

- An arm whose pattern is undecided, and whose guard is not known to be false, ends the choice at compile time: the `match` is decided when the program runs, as
  it already was for a guard that is known only at run time.
- Two known strings are compared (`_same_known_string`), so such a `match` has its value at compile time too.

Tests: `tests/match-known-scrutinee.test.yo`.
