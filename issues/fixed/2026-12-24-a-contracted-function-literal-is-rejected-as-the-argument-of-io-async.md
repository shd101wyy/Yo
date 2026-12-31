# A function literal with a contract is rejected as the argument of `io.async`

**Status:** fixed (v0.2.96)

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

`evaluated_for_verify` (`src/evaluator/builtins/contracts.yo`) evaluates a
literal's clause with the `ctx.expected_type` of the literal itself, which `io.async` sets to its operand's function type, so
the clause's `bool` is unified with it.

## The same error for a trait's clause in an `impl`

Found 2026-12-25. A method takes the clause of its trait, and a clause that is a `match` is refused when the method's result
is a `Result`:

```yo
Tr :: trait(
  m : (fn(self : &Self, k : i32, ensures(match(&r, .Ok(n) => (n.* < i32(1000)), .Err(n) => (n.* < i32(1000))))) -> (r : Result(i32, i32)))
);
X :: struct(q : i32);
impl(
  X,
  Tr(
    m : (fn(self : &Self, k : i32) -> (r : Result(i32, i32)))(.Ok(k))
  )
);
main :: (fn() -> unit)({
  _ := X(q : i32(0)).m(runtime(i32(1)));
});
export(main);
```

```
error[E0601]: Incompatible type with expected type:
- Expected: fn(self : &X, k : i32) -> Result(i32, i32)
- Actual  : bool
  --> main.yo:2:67
  |
2 |   m : (fn(self : &Self, k : i32, ensures(match(&r, .Ok(n) => (n.* < i32(1000)), .Err(n) => (n.* < i32(1000))))) -> (r : Result(i32, i32)))
  |                                                                   ^
```

## Fix

`evaluated_for_verify` evaluates a clause without an expected type. That happens only in a module the
verifier targets, which a `.test.yo` file is not, so the test is a CLI case:
`tests/cli-cases/a-clause-is-not-judged-at-its-functions-expected-type`. What the programs do is in
`tests/async/io-async-operand.test.yo` and `tests/contracts-inherited.test.yo`, whose cases passed before as well.
