# A reference result with a run-time `ensures` rejects an indexed place as its value

**Severity:** S2 — a function returning `&T` with a run-time `ensures` does not compile when its value (the tail or a `return`) lends an element of a collection, `&xs(i)`: the evaluator reports a raw pointer in safe code on the compiler's own exit binding, though the same function without the `ensures` compiles.

- Filed: 2026-12-15, by the `fix/develop-every-return-ensures` lane, while checking the `:=` form of the exit binding for issues/fixed/2026-12-01-a-runtime-ensures-rejects-a-body-whose-every-path-returns.md. Not caused by that fix: v0.2.88 (the seed) reports the same error.
- Status: open.

## Reproducer

`issues/repros/2026-12-15-a-reference-result-with-an-ensures-rejects-an-indexed-place-as-its-value.yo`:

```yo
{ ArrayList } :: import("std/collections");
last :: (fn(xs : &ArrayList(i32), requires(xs.len() >= usize(2)), ensures(xs.len() >= usize(2))) -> &i32)({
  &xs(usize(1))
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(-1));
  xs.push(i32(4));
  v := last(&xs).*;
  assert(v == i32(4), "last");
});
export(main);
```

`yo compile` (v0.2.88, and develop `239c917dc` with the fix above):

```text
error: Raw pointer values are not available in safe code: '__yo_contract_ret_0' has type '*(i32)'.
  --> tmp/fixme4.yo:2:107
  |
2 | last :: (fn(xs : &ArrayList(i32), requires(xs.len() >= usize(2)), ensures(xs.len() >= usize(2))) -> &i32)({
  |                                                                                                           ^^^^^^^^^^^^^^^^^^^
```

An early `return(&xs(usize(0)))` in such a function fails the same way at the
`return`.

## Root cause

`src/evaluator/builtins/contracts.yo`'s `_checked_exit` binds each exit's
value before asserting the clauses. For a reference result the wrapper passes
no result type (a projection's value is the place's address,
`rewrite_projection_tails`), so `_build_result_binding` writes
`__yo_contract_ret_K := v`. An indexed place lent through `Index` evaluates
to its address, `*(i32)`, and binding that address to a local is the
safe-mode raw-pointer rejection in the `:=` path. The binding needs the
reference type (`&T`), or the exit must keep the projection unbound.

## Test

To land with the fix: the reproducer as a `tests/contracts-every-return.test.yo`
row that compiles and runs, and the same with an early `return(&xs(i))`.
