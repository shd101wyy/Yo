# An `ensures` on a function returning a `&mut`-holding value is E0912 on the hidden `__yo_contract_ret_0`

**Severity:** S2. A valid program is rejected, and the diagnostic names a compiler-synthesized binding the program never wrote.

Found 2026-12-14 by the coordinator while probing the second reader's F1 on `v0289/g15b` (`5c66fb965`). It reproduces on the
released v0.2.88 seed and on g15b's stage 1. Without the `ensures` clause the same function checks clean.

## Reproducer

`issues/repros/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912/main.yo`:

```yo
Writer :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &mut(i32, p)));
f :: (fn(buf : &mut i32, ensures(buf.* == i32(5))) -> Writer(buf))({
  buf.* = i32(5);
  Writer(buf)(r : buf)
});
drain :: (fn(generic(p : Origin), w : Writer(p), ensures(true)) -> unit)({
  w.r.* = i32(-1);
});
export(Writer, f, drain);
```

`yo check` (v0.2.88):

```text
error[E0912]: Cannot return the local borrow `__yo_contract_ret_0`: it borrows `buf` with `&mut` and is second-class, so it may not cross the function boundary (no return, store, escaping capture or spawn).
  --> main.yo:2:68
help: read the value out first — copy it into an owned local (`v := __yo_contract_ret_0;`) and return that, or return the value of an operation on it (`return((__yo_contract_ret_0 + i32(0)))` for a scalar)
```

## Root cause (to confirm)

The contract wrapper binds the body's result to the hidden `__yo_contract_ret_0` to check `ensures` against it and then
returns that binding. For a result that carries a `&mut` origin the binding is a second-class local borrow (E0912), so the
return of the wrapper's own temporary is judged as a user's return of a local borrow. The wrapper's binding should carry the
result's declared origin (`Writer(buf)`), as the unwrapped body's tail does; the help text should never offer the hidden name.

## Test

A cli case with the reproducer: `yo check` rc 0 (and `yo compile` + run prints nothing and exits 0).

## Fix

Fixed twice over in v0.2.90, by two lanes merged in the same release. `v0290/gen-capture` made the hidden
`__yo_contract_ret_K` a holder that `bind` registered, judged by the return rule
(`issues/fixed/2026-12-16-a-holder-of-a-parameters-lend-cannot-be-returned-by-its-name.md`, `_lb_root_is_bound_holder`);
`v0290/ref-ensures` stopped treating the binding as a second-class borrow at all (`is_contract_exit_name`, below). Both
tests are in `tests/contracts-every-return.test.yo` ("a result holding a `&mut` parameter's origin passes through the
checked exit" and "a &mut holder result under an ensures that reads its parameter").

The binding the wrapper threads an exit's value under is the value written at the exit on its way out, not a borrow
the program wrote, so the second-class rule (decision 18 rule 1, decision 38 A: a result that names a local borrow is
E0912, a rule about the spelling) does not apply to it: `local_borrow_result_borrow_of` (src/evaluator/utils.yo)
returns no borrow for a binding the compiler named (`is_contract_exit_name`, src/expr-info.yo, the test #2489's
`lower_unreached_contract_exit` reads too). The value is still judged: `return_check` reads the binding's places, so
a holder that lends a parameter its origin does not name is E0923, as at the written tail. The binding's borrow
covers the clauses read-only (`local_borrow_register`, the same change as
`issues/fixed/2026-12-15-a-reference-result-with-an-ensures-rejects-an-indexed-place-as-its-value.md`), so the
reproducer's `ensures(buf.* == i32(5))` reads `buf` while the result holds it, and a clause that writes it is E0911.

A holder over a local of the body is still rejected, but as E0911 on the hidden binding, not as the E0912 the function
without the clause reports: `issues/2026-12-15-a-result-rule-under-a-run-time-ensures-reports-the-hidden-exit-binding.md`.

Test: `tests/contracts-every-return.test.yo` ("a &mut holder result under an ensures that reads its parameter": the
reproducer's `make_writer` and `drain_writer`, run end to end).
