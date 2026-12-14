# A per-step clause's read of `a` is either `arg has no ExprInfo` or E0927 at the closure's parameter

**Severity:** S2 — every CV-1a fixture whose clause reads the resume's argument is rejected; the coroutine contract cannot be written at all, and the failure names neither the clause nor the real cause (`src/` is the lane's own code, so this is not miscompilation).

## Symptom

With CV-1a's splice, any clause that reads its binder `a` fails. The first `tests/generators/spec/coro-accepts-violated.yo` (`accepts(c, a => (a >= i64(0)))`) reported:

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
  --> tests/generators/spec/coro-accepts-violated.yo:6:31
```

The same read of the same builtin's result outside a contract works (`tmp/e2`): `cvarg := __yo_coro_arg(); assert((cvarg.* >= i64(0)), "ok");` checks and runs.

## Root cause

The splice lowered `a` to `__yo_coro_arg().*`. `evaluate_coro_arg` records a `&R` ExprInfo on the **call** node (`src/evaluator/builtins/gen.yo`), but the evaluator's `.*` arm for a place whose type is a reference admits only an atom or a `.<field>` call as its object (`src/evaluator/exprs/property-access.yo`, the `rr_deref_of_deref` arm: "A call's result is excluded: its C is the place it yields already"). A plain call is not a projection call (`projection_call_mode_of` is `.None` for it), so the `.*` node reaches the argument check with no ExprInfo and the internal message is printed.

Binding the argument first, so the deref's object is an atom, fixes that — the atom's `.*` is the reference-deref arm and is recorded. The first attempt at that (`src/evaluator/builtins/gen.yo`, the splice's entry binding) synthesized `mut(__yo_cv_oarg) := __yo_coro_arg()`. The parse-time `desugar_if_calls` that lowers `mut(name)` to the bare name has already run when the splice rewrites the body, so the evaluator read the wrapper as the deleted local-borrow spelling:

```text
error[E0927]: A local borrow (`y := &mut place`) needs a place: a variable, or a field path rooted at one (`x`, `h.n`, `a.b.c`).
  --> tmp/l4.yo:5:37
```

## Fix

The splice declares the bare atom `__yo_cv_oarg` (`_snapshot_stmt` in `src/evaluator/builtins/gen.yo`), which is the form `desugar_if_calls` leaves behind: a `:=` binding of the reference value. Its name starts with `__yo_cv_o` (the snapshot prefix), so the frame layout excludes it from the coroutine's fields (VERDICTS-118 hand-over 5), and the re-set `__yo_cv_oarg = __yo_coro_arg()` at each resume entry needs no `mut` marker because `binding_require_mut` exempts `__` names.

## Tests

- `tests/generators/spec/coro-accepts-violated.yo`, `-accepts-generic-consumer`, `coro-mean`, `-exchange`, `-fill-old-mut-arg`, `-accepts-kept-under-erase`, `-clause-keeps-send`: all rejected before, all reach their designed outcome after.
- `tests/cli-cases/contracts-runtime-coro-accepts-fails-at-a-resume`: compile failed before, passes after.
- `tests/coroutines.test.yo`'s five CV-1a cases.
