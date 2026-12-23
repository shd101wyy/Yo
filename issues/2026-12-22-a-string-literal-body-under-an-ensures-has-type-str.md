# A string literal as the body of a function with an `ensures` has type `str`, not `&str` (E0604)

**Severity:** S3 — a valid function is rejected; without the `ensures` it checks, and `String.from(...)` is a way round.

Found 2026-12-22 by lane `v93-k2` with the v0.2.91 seed.

## Reproducer

```yo
pick :: (fn(b : bool, ensures(r.len() > usize(0))) -> (r : &(str, static)))("x");
main :: (fn() -> unit)({});
export(main);
```

`yo check`:

```text
error[E0604]: Function body has type `str`, but the declared result type is `&str`.
  --> tmp/a.yo:1:77
  |
1 | pick :: (fn(b : bool, ensures(r.len() > usize(0))) -> (r : &(str, static)))("x");
  |                                                                             ^^^
```

The same body is accepted without the `ensures`, labeled result or not. A body that yields a reference *binding*
(`if(b, x, x)` with `x : &str`) is accepted with the `ensures`. An enum payload `w : &(str, static)` returned from a
`match` under an `ensures` fails the same way: `Expected: str`, `Actual: &str`.

## Root cause (to confirm)

The hidden exit binding of the contract wrapper is bound as the declared result
(`_bind_contract_exit_reference`, `src/evaluator/exprs/initialization-assignment.yo`, the fix of
`issues/fixed/2026-12-15-an-ensures-on-a-function-returning-a-reference-is-a-raw-pointer-in-safe-code.md`). A body whose
value is not a place (a literal, a payload that is itself a reference) seems to be checked against the pointee type
instead of the reference type.
