# A reference result with a run-time `ensures` rejects an indexed place as its value

**Severity:** S2 — a function returning `&T` with a run-time `ensures` does not compile when its value (the tail or a `return`) lends an element of a collection, `&xs(i)`: the evaluator reports a raw pointer in safe code on the compiler's own exit binding, though the same function without the `ensures` compiles.

- Filed: 2026-12-15, by the `fix/develop-every-return-ensures` lane, while checking the `:=` form of the exit binding for issues/fixed/2026-12-01-a-runtime-ensures-rejects-a-body-whose-every-path-returns.md. Not caused by that fix: v0.2.88 (the seed) reports the same error.
- Status: fixed (lane `v90-ref-ensures`).

## Reproducer

`issues/repros/2026-12-15-a-reference-result-with-an-ensures-rejects-an-indexed-place-as-its-value.yo`:

```yo
{ assert } :: import("std/assert");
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

## Same bug, filed again

Lane `v90-s1-vpin` filed the same failure on its parked branch `v0290/s1-vpin` as
`2026-12-15-an-ensures-on-a-function-returning-a-reference-is-a-raw-pointer-in-safe-code.md`
(S2): every reference result with a run-time `ensures` failed, even `ensures(true)` over a tail that names a
reference parameter, and `-> &mut(i32, buf)` with `ensures(buf.* == i32(5))` the same. Its reproducer:

```yo
sel :: (fn(s : &i32, ensures(true)) -> &(i32, s))({
  s
});
export(sel);
```

The indexed place was one value among many: the exit binding held the projection's address as a raw pointer whatever
the body yielded. This doc covers both; the `s1-vpin` copy is dropped when that branch is rebased.

## Fix

The binding is the declared reference.

- `wrap_function_body_with_contracts` (src/evaluator/builtins/contracts.yo) is told the reference result's mode
  (`result_ref`, from src/evaluator/calls/function-type.yo and, for a closure that implements a trait member,
  src/evaluator/values/anonymous-function.yo). Each exit yields its binding as a projection result written as the bare
  name, `&__yo_contract_ret_K.*` (`rewrite_projection_tails` on the atom). A body that is its result node alone
  (`(fn(...) -> &T)(&s.*)`) carries the marker's `auto-generated://` path on its token, so the wrapper's nodes take the
  token of its head instead and read as the program's code.
- The evaluator binds an exit binding whose value is a projection's result spine (`is_projection_result_value`, moved to
  src/evaluator/utils.yo) as a reference of the function's declared result type, `&T` or `&mut T` with its origin
  (`_bind_contract_exit_reference`, src/evaluator/exprs/initialization-assignment.yo), so a clause reads the result as
  written (`r.*`). Each place in the value was judged by the root rule at the tail or `return` that yields it, so the
  rule does not judge the binding again at the exit (`_projection_root_name_error`, src/evaluator/builtins/ptr-fns.yo).
  Codegen declares it `T* r = <address>` (`_generate_inout_local_binding`, src/codegen/exprs/init-assignment.yo).
- The binding holds the parameters the result may point into (those its origin names, every reference parameter for an
  elided one). The clauses are written in the signature, before the binding, so an exit binding's borrow starts at the
  module's start and is read-only whatever the result's mode (`local_borrow_register`, src/evaluator/utils.yo): a
  clause may read those places (`ensures(buf.* == i32(5))` on a `-> &mut(i32, buf)`) and may not write them. Before
  this, a clause that grows the list the result points into (`ensures(grow_list(xs))` on `-> &mut i32` yielding
  `&mut xs(0)`) compiled and the caller's write through the result was a heap use-after-free under ASan.
- A node that never completes is a result spine too (it yields no value; each `return` in it is a result position of
  its own), so a reference result whose every path returns reaches the `:=` form of `lower_unreached_contract_exit`.
- A rewritten `r.*` receiver is recorded by position and now by name (`_reference_deref_site_key`): the receiver of
  `&__yo_contract_ret_K.*` sits just past the name, and that offset can be where a later `return`, and so the next exit
  binding's name, starts. Two different names never share a site.

The reproducer also imports `assert` now, which it used without importing.

Tests: `tests/contracts-every-return.test.yo` (an indexed place at the tail and at a `return`; `ensures(true)` over a
reference parameter; a block-less projection and a `&Dyn` one; a `&mut` projection whose clause reads the parameter and
the result; a reference result whose every path returns, the `:=` form; a compile-time function whose every path
returns, the `::` form; a clause that writes the result's place is "Cannot write `xs` here");
`tests/cli-cases/contracts-runtime-reference-result` (a value that breaks the clause still stops at `ensures failed`).
