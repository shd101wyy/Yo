# A run-time `ensures` rejects a body that only panics

**Severity:** S2 — a function with a run-time `ensures` whose body is `panic("todo")` does not compile, and the
diagnostic (E0901) names `__yo_contract_ret_K`, a binding the program never wrote, and suggests
`derive(never, Copy, Clone)`. Without the `ensures` the same function compiles. A stub is the first thing written
under a new contract.

- Filed: 2026-12-22, from the verification audit (reproducer found there with v0.2.91).
- Status: fixed 2026-12-22 (branch `v0293/panic-only-ensures`).

## Reproducer

```yo
{ panic } :: import("std/assert");

is_prime :: (fn(n : u32, ensures(r == (n == u32(2)))) -> (r : bool))({
  panic("todo")
});

main :: (fn() -> unit)({
  _ := is_prime(u32(2));
});
export(main);
```

`yo check` (v0.2.91):

```text
error[E0901]: use of moved value: cannot copy `__yo_contract_ret_14`, whose type `never` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed (a `&T` parameter or a `match`/`for` binding), and a borrow cannot give the value away. Take the parameter by value (`x : T`, without `&`) to own it.
  --> bug_never.yo:3:70
```

With an `ensures` that calls a method on the result (`ensures(r.len() > usize(0))`, a `String` result) the same
body is E0610, `No method "len" on never`.

A second bug sits behind it. An argument of `return` that has type `never` does not compile with or without an
`ensures`:

```yo
{ panic } :: import("std/assert");
f :: (fn(n : i32) -> i32)({
  return(panic("todo"));
});
main :: (fn() -> unit)({
  _ := f(i32(2));
});
export(main);
```

```text
error[E1301]: internal compiler error: return expression missing temporary variable name
```

A third one was hidden by the first: a generic function that returns its own `T` rejects the same body, also with or
without an `ensures`:

```yo
{ panic } :: import("std/assert");
same :: (fn(generic(T : Type), x : T) -> T)({
  panic("todo")
});
main :: (fn() -> unit)({
  _ := same(i32(2));
});
export(main);
```

```text
error[E0604]: Incompatible function return type for:
- Expected: T
- Given  : never
```

## Root cause

`_checked_exit` (`src/evaluator/builtins/contracts.yo`) checks an exit by binding its value,
`(__yo_contract_ret_K : T) = <value>`, asserting the clauses on that name, and yielding the name. A typed
declaration takes the type of the value it is given (`nv_value_ty` in `src/evaluator/exprs/assignment.yo`), so for
a `panic` the name has type `never`: the clauses read a `never`, and the yield copies one, which no rule allows.

`lower_unreached_contract_exit` already handles an exit that is never reached, but recognized one only by its
control flow (`return`, `break`, `continue`; the fix of
`issues/fixed/2026-12-01-a-runtime-ensures-rejects-a-body-whose-every-path-returns.md`). A `panic` carries none: it
says that it does not come back through its type.

The second one: `attach_temp_variable_to_expr` gives a `never` expression no temporary, since C would declare it
`void`, and `generate_return` (`src/codegen/exprs/return.yo`) treated a missing temporary as a compiler error for
every type but `unit`.

The third one: a generic body is checked against its declared result at its definition (`dg_check_result` in
`src/evaluator/calls/function-type.yo`, and the anonymous twin in `src/evaluator/values/anonymous-function.yo`). A
concrete type never satisfies a binder `T`, and `never` counted as a concrete type.

## Fix

- `lower_unreached_contract_exit` also accepts a value of type `never`: the binding is lowered to the value and
  carries the `return` control flow, so the wrapper's block ends there and no assert after it is evaluated or
  emitted. A binding a program wrote is not affected (`is_contract_exit_binding`).
- `generate_return` emits a `never` argument as a statement and returns nothing after it.
- The two definition-time result checks skip a body of type `never`, as the concrete path does. A specialization
  already gives such a body the declared result (`adopt_never_type`).

What is left is a binding the program writes itself, `x := panic("todo")`:
`issues/2026-12-22-a-binding-of-a-never-value-is-e0901-at-its-use-or-invalid-c.md`.

## Test

`tests/contracts-every-return.test.yo`: "a body that is only a panic compiles under an ensures, for a Copy, an
owned, a reference and a generic result", "a generic function whose body is only a panic fits its T result, with and
without an ensures", and "a return whose argument is a panic or an exit compiles with and
without an ensures".
