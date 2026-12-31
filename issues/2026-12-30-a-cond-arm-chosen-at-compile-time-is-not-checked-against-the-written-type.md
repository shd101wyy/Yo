# A `cond` arm chosen at compile time may be a `&&T` where a `&T` is written

**Severity:** S3: a program that should be refused compiles, and gives the right answer.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := i32(6);
  y := i32(7);
  a := &x;
  b := &a;
  c := &y;
  (r : &i32) = cond(false => c, true => b);
  println(`${r.*}`);
});
export(main);
```

It compiles and prints `6` (v0.2.97, 2026-12-30). With a condition that is known at run time alone, in either order of the arms and
with `if` too, the same arm is refused:

```
error[E0601]: Incompatible type with expected type:
- Expected: &i32
- Actual  : &&i32
```

So are a binding with a written type (`(r : &i32) = b`), a `match` arm and a `return`
(`issues/fixed/2026-12-29-a-reference-to-a-reference-passed-for-a-reference-is-c-that-does-not-compile.md`, the table): nothing coerces
a reference to a reference into a reference to its referent.

## Cause

Not looked into. The arm that a compile-time condition chooses is taken as the value of the `cond` without the check that the arms of
a run-time condition get.

## Repair

Refuse it as the other forms are. `tests/reference-to-a-reference.test.yo`, "a `cond` arm of a reference type gives the number", holds
the accepted form today and changes with it. Until then the lowered body reads through the outer reference, as the C does
(`Lower._referent_for`, `src/evaluator/yir-build/walk.yo`), and that function goes when the program is refused.
