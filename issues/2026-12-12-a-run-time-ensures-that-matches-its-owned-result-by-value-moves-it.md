# A run-time `ensures` that matches its owned result by value moves it

**Severity:** S3. A compile error with a workaround (`match(&r, …)`), but the error names a compiler-made binding the
user never wrote.

Found 2026-12-12 by the v0.2.88 lane `gen23` (GENERATORS G-3, G15a), reproduced with the tree built from `v0288/gen3`
over develop `6cb0c906f`.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
f :: (fn(x : i32, ensures(match(r, .Ok(_) => true, .Err(_) => false))) -> (r : Result(i32, String)))(
  cond((x > i32(0)) => .Ok(x), true => .Err(String.from("neg")))
);
main :: (fn() -> unit)({
  match(f(i32(3)), .Ok(d) => println(`${d}`), .Err(_) => println("e"));
});
export(main);
```

`yo compile` (no `Pragma.Verify`, so the clause is an assert):

```
error[E0901]: use of moved value: `__yo_contract_ret_9`
help: run `yo explain E0901` for more information
```

A `yields(g, r => match(r, …))` clause over a `Result` item fails the same way at each `yield`, naming
`__yo_yields_item` and suggesting `match(&__yo_yields_item, …)`.

## Root cause

The run-time splice (`wrap_function_body_with_contracts` in `src/evaluator/builtins/contracts.yo`; for `yields`,
`splice_yields_checks` in `src/evaluator/builtins/gen.yo`) binds the result to a fresh name, renames the label in each
predicate to that name, asserts the predicates and then returns (or yields) the binding. A predicate is ordinary code
there, and a `match` takes an owned scrutinee by value, so the assert moves the result before it is returned. Under
`Pragma.Verify` the same clause checks, because the predicate is never run.

Writing `match(&r, …)` compiles and runs in both modes. The open question is the fix's shape: either a predicate reads
its result as a borrow (the label is bound `&T` in the assert, as a spec reads it), or the error is reported on the
user's label with the `&r` repair. A contract never consumes what it describes, so the first matches the spec reading.
