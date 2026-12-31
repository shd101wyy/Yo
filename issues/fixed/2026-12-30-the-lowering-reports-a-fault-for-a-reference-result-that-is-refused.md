# The lowering reports a fault for a body whose reference result is refused

**Severity:** S3 (a false fault of the builder of lowered bodies, for a program that is refused anyway; the tests leg of `scripts/yir-lower-all.sh` is red)

**Status:** fixed (v0.2.98).

## Reproducer

```yo
comptime_expect_error(
  result :: (fn(s : &i32) -> &i32)({
    v := s.*;
    v
  }),
  "a projection: its result is a reference"
);
main :: (fn() -> unit)(());
export(main);
```

`YO_YIR=survey yo check` accepts the file and prints

```text
[yir] fault no-record: body fixme.yo:2:36: the node `.` has no ExprInfo at fixme.yo:4:5
[yir] refused: 1
```

Three bodies of `tests/borrow-spelling.test.yo` have it: lines 1003 (a reference result of a call that holds a local), 1222 and
1229 (this shape, with `&` and `&mut`).

## Root cause

`rewrite_projection_tails` writes a bare name in a result position as `addr_of(name.*)`, for a reference binding. For any other name
`evaluate_address_call` evaluates the name alone, so the node `name.*` has no record, and the body is typed `T` where a reference result's body
is `*(T)`: the body check refuses it after the YIR builder's hook ran. The hook leaves such a body out by `_mistyped`
(`src/evaluator/yir-build/build.yo`), which skipped every reference result.

## Fix

`_mistyped` judges a reference result too, by the test of the body check: the body's type against `*(T)`, except for the unsize of a lent place
(decision 49). The body is counted "skipped: mistyped body".

Test: `tests/yir/dump/lowered/refused-results.yo` (`tests/internal/yir-build-lowered.test.yo`).
