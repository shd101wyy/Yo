# `while(comptime(cond), …)` accepts a condition that only the run knows

**Severity:** S3: the loop is an ordinary loop at run time and computes the right value, but the program asked for it to be unrolled and is not told.

Found on 2027-01-01 in the sweep of the manual for v0.3.0, with a compiler of that base.

```yo
{ println } :: import("std/fmt");
f :: (fn(x : i32) -> i32)({
  mut(s) := i32(0);
  while(comptime(s < x), {
    s = (s + i32(1));
  });
  s
});
main :: (fn() -> unit)(println(`${f(i32(3))}`));
export(main);
```

It compiles and prints `3`. `CONTROL_FLOW.unrolled-loop` (`plans/DECISIONS.tsv`) says that such a condition is an error, and the compiler has
the message for it:

```text
"while comptime(...)" requires a compile-time known condition, but the condition evaluates to a runtime value.
Remove the "comptime" modifier to use a runtime while loop: `while cond, body`.
```

## Cause

`src/evaluator/exprs/while.yo` gives that error when the condition has no value (`condition_value.is_none()`). A condition over a parameter or a
`mut` local of a function that is being defined has a value, `UnknownVal`, which the line before it does count as not known.

## Direction

Refuse an `UnknownVal` too, where the body is a run-time function's and is not evaluated for a `comptime_fn`. `docs/en-US/CTFE.md` ("Loops") and its
twin say what happens today and change with it.
