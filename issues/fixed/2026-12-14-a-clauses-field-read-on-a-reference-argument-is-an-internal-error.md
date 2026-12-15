# A per-step clause's field read on a reference resume argument is an internal error

**Severity:** S2 — every coroutine whose resume type is a reference (`&T` or `&mut T`) and whose `accepts`, `yields` or `completes` clause reads a field of the argument (`w.load`) fails to compile with an internal message, in every mode. `tests/coroutines.test.yo` (its `cv_controller`, §6's controller at `R = &World`) did not compile at all, so none of its 37 tests ran.

## Reproducer

`tests/coroutines.test.yo` with the stage 1 of `679ef41da`:

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
    --> ./tests/coroutines.test.yo:586:31
    |
586 |     ensures(accepts(c, w => (w.load >= i64(0))), yields(c, (w, over) => (over == (w.load > limit))))
    |                               ^
```

`yo verify tests/generators/spec/coro-clause-keeps-send.yo` reports the same at its `w.load`. Measured variants (`yo verify`, the same binary): `w.load` and `w.tick` at `&World` and `w.load` at `&mut World` fail; `ok_w(w)` (the argument passed whole) and `w.*.load` (written with the deref) pass.

## Root cause

The CV-1a splice (`_subst_coro_arg`, `src/evaluator/builtins/gen.yo`) lowers each read of the binder `a` to `__yo_cv_oarg.*`, the argument of the resume in progress: a value of type `R`, not a binding. When `R` is a reference, `a.load` became a field read on a reference-typed value. Yo reads a field through a reference implicitly only on a reference binding (`w.load` on `w : &World` is `w.*.load`); on any other expression of reference type the deref is spelled, so the evaluator recorded no ExprInfo for the read and the comparison's argument check printed the internal message. In the function's own clauses and in the body, the binder is a reference binding, so the same text works there.

## Fix

When `R` is a reference, a field read on the binder lowers to the referent, `__yo_cv_oarg.*.*.field`, what `w.load` means on a reference binding. A method call keeps the reference as its receiver (`buf.len()` already worked), and the argument passed whole keeps type `R`. Whether `R` is a reference is read from the function's evaluated result type (`_coro_slot`), which `splice_yields_checks` now receives from `src/evaluator/calls/function-type.yo`.

## Tests

- `tests/coroutines.test.yo` compiles; "a coroutine whose clauses read a borrowed argument stays Send (CV-1a)" (`R = &World`, `w.load` in `accepts` and `yields`) and the new "a field read on a reference argument reads its referent (CV-1a)" (`R = &mut World`, `w.load` in `accepts` and in `old(...)`) pass.
- `tests/internal/verifier-assumed.test.yo`, "a per-step clause's reference binder reads the argument's referent": `coro-clause-keeps-send` loads as a verify target.
