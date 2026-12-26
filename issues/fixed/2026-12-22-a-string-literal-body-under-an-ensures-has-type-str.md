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

A `return(...)` of a literal passed `yo check`, and the hidden binding was typed `str` over a `&str` value: the lowered
body broke rule V4 (`YO_YIR=survey`: "the value has type &str and its destination _2 has type str").

## Root cause

A `&(str, static)` result is held in a value slot, `ValueSlot(&str)`, so `t_slot_is_borrow` is false of it. The wrapper of
a contracted body (`wrap_function_body_with_contracts`, called in `src/evaluator/calls/function-type.yo`) binds each
exit's value untyped for a reference result and at the recorded result type otherwise, and the recorded expression is the
pointee's: the binding was `(ret : str) = v`.

## Fix

A value slot that holds a reference (`t_slot_is_value_ref`) binds untyped too. Test: `tests/exit-reference-value.test.yo`,
"a static view result under an ensures".
