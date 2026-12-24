# A function literal with a contract is rejected as the argument of `io.async`

**Severity:** S2 (a valid program is rejected)
**Found:** 2026-12-24, writing the tests of the double free under a run-time `ensures`

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn(io : Io) -> unit)({
  x := io.await(io.async((fn(e : Io, ensures(r > i32(0))) -> (r : i32))(i32(4))));
  println(&x);
});
export(main);
```

```
error[E0601]: Cannot unify incompatible types: "bool" and "fn(e : Io) -> i32"
```

The error stands at the clause. Without the `ensures` the program compiles, and so does a contracted literal bound to a name
or passed to a parameter `f : Impl(Fn(a : i32) -> i32)`. No other form gives an `io.async` body a contract:
`(e : Io, ensures(...)) => ...` is rejected too ("expected 1 regular parameters, got 2").

## Cause

Read from the source, not proved by a fix: `evaluated_for_verify` (`src/evaluator/builtins/contracts.yo`) evaluates a
literal's clause with the `ctx.expected_type` of the literal itself, which `io.async` sets to its operand's function type, so
the clause's `bool` is unified with it.
