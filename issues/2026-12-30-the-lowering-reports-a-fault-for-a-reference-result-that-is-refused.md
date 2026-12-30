# The lowering reports a fault for a body whose reference result is refused

**Severity:** S3 (a false fault of the builder of lowered bodies, for a program that is refused anyway; the tests leg of `scripts/yir-lower-all.sh` is red)

**Status:** open. v0.2.96 has it too. CI runs the script for `std` and `src` only, where no body has this shape.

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

## What is known of the cause

The tail `v` stands as a `.` node in the body the builder gets, and that node was never evaluated: the function's result is
refused at that point ("a projection: its result is a reference"), and `comptime_expect_error` takes the error. The builder meets
a body that the evaluator refused and calls the missing record a fault. A refused body that is no trial has no reason of its own
in LOAN_FACTS_PASS §2 to be left out by.
