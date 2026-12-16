# A result rule under a run-time `ensures` reports the hidden exit binding, at the body's brace

**Severity:** S3 — a program the rules reject is still rejected, but the diagnostic names `__yo_contract_ret_K`, a
binding the program never wrote, points at the body's `{` instead of the value, and for a block-local lend reports
E0911 where the same function without the `ensures` reports E0912 at its tail.

Found 2026-12-15 by lane `v90-ref-ensures` (Claude Opus 5.5) while checking that the fixes of
`issues/fixed/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912-on-the-hidden-result.md` and
`issues/fixed/2026-12-15-a-reference-result-with-an-ensures-rejects-an-indexed-place-as-its-value.md` keep every result
rule. The v0.2.88 seed reports the same E0911.

## Reproducer

```yo
Writer :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(i32, p)));
bad :: (fn(buf : &mut i32, ensures(true)) -> Writer(buf))({
  mut(x) := i32(1);
  Writer(buf)(r : &mut x)
});
export(Writer, bad);
```

`yo check`:

```text
error[E0911]: Cannot bind `__yo_contract_ret_0` to `begin(x := i32(1), Writer(buf)(r : &mut(x)))`: the value holds a reference to `x`, a binding of the block or `match` arm that produced it, and `x`'s scope ends with that block or arm, while `__yo_contract_ret_0` lives on, so the reference would outlive the storage it points into.
  --> n2.yo:2:59
  |
2 | bad :: (fn(buf : &mut i32, ensures(true)) -> Writer(buf))({
  |                                                           ^^^^^
help: declare `x` before the block, or read what `__yo_contract_ret_0` needs out of it inside the block
```

Without the `ensures`:

```text
error[E0912]: Cannot return a value holding `x`: the origin names a local of this function, and a result may name only origin parameters or reference-typed parameters' places.
  --> n2_plain.yo:4:3
```

A result over a parameter its origin does not name (`Writer(buf)(r : other)`) is the right E0923 with an `ensures`,
but it points at the body's `{` (the exit binding's token) rather than at the value.

## Root cause

`wrap_function_body_with_contracts` (src/evaluator/builtins/contracts.yo) binds the body's value to the exit binding,
`(__yo_contract_ret_K : T) = <body>`, and the rules for a binding judge it before the rules for a result do: the
block-local root rule (`_chain_block_local_error`) sees a binding that outlives the block, and the result rule
(`return_check`) judges the binding at the binding's token, the body's.

## Fix direction

Judge an exit binding's value as the result it is: skip the binding rules that a result rule covers for a binding
`is_contract_exit_name` names (as `local_borrow_result_borrow_of` does since the fix above), and give the exit binding
the token of the value it binds, so the result rule points at the tail or the `return`.

## Test

To land with the fix: the reproducer as a `comptime_expect_error` row in `tests/contracts-every-return.test.yo`
expecting "Cannot return a value holding `x`", and a cli case whose golden shows the position of the tail.
