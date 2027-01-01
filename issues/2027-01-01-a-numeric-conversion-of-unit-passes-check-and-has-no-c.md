# A numeric conversion of a unit value passes `check` and has no C

**Severity:** S3: `yo check` accepts an invalid program, and a build of it is an internal compiler error.

**Found:** 2027-01-01. Not repaired.

```yo
main :: (fn() -> unit)({
  x := i32(());
  _ := x;
});
export(main);
```

`yo check` says OK, `yo compile`:

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: unlowered: i32
```

`f32(())`, `u8(())` and `char(())` behave the same. `bool(())` is refused with E0606.

## Cause

`try_to_convert_to_numeric_type` (`src/evaluator/calls/numeric-type.yo`) gives a source of type `unit` an unknown value of the
target type. The branch is for a source that the evaluator has not resolved yet, whose placeholder type is `unit`: a trial of a
generic definition leaves one behind. A unit value that the program wrote looks the same.

## What a repair needs

The placeholder has to be told apart from a unit value: either a type of its own, or the branch only while a definition with
open type variables is tried.
