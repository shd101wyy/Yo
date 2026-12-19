# A reference result read by its `ensures` is E0621 in the proving mode

**Severity:** S2 — a function returning `&T` or `&mut T` whose `ensures` reads the result as written (`ensures(r.* > i32(0))`) does not compile in a module a command proves: E0621 on `r.*`. The same function compiles in `runtime` mode, and S6a makes every module `yo check`, `yo compile` and `yo build` reach a proved one, so the cli case `contracts-runtime-reference-result` stopped building.

- Filed: 2026-12-18, by the `v91-s6a` lane, from the S6a cli-diff run (`contracts-runtime-reference-result`: "stdout_keep_match matched nothing").
- Status: fixed on `v0291/s6a`. Not caused by S6a: integ/v0291 at `c32c98c210` (v0.2.90-based) reports the same error for the file under `pragma(Pragma.VerifyOrAssert);`.

## Reproducer

`issues/repros/2026-12-18-a-reference-result-read-by-its-ensures-is-e0621-in-the-proving-mode.yo`, checked with `yo check` (S6a: the file is proved), or before S6a with `pragma(Pragma.VerifyOrAssert);` on its first line:

```yo
pick :: (fn(p : &i32, q : &i32, requires((p.* > i32(0)) && (q.* > i32(0))), ensures(r.* > i32(0))) -> (r : &i32))(
  cond(
    (p.* > q.*) => p,
    true => q
  )
);
export(pick);
```

```text
error[E0621]: `r` has type `i32`, a value: `.*` reads through a reference (`&T`, `&mut T`), a raw pointer (`*T`) or a `Deref` type (`Box`, `Rc`, `Arc`), and `i32` is none of them.
```

## Root cause

The proving mode evaluates each clause once more for the verifier ("one diagnostic evaluation pass", `try_to_implement_function_by_function_type` in `src/evaluator/calls/function-type.yo`). That pass binds every parameter as the reference it is (`variable_set_is_imm_borrow` / `variable_set_is_ref`, decision 43 step 2 N1e-1), but it bound the result label at the result slot's pointee type with no reference mark, so `r` read as an `i32` value. The run-time check binds it as the declared reference (`_bind_contract_exit_reference`, #2514), which is why `runtime` mode compiled.

## Fix

The result label is marked like a parameter: an imm borrow for `&T`, a mutable reference for `&mut T`. Test: the cli case `tests/cli-cases/contracts-runtime-reference-result` (`yo build run` proves the package since S6a) and `tests/cli-cases/check-proves-a-reference-result-ensures`.
