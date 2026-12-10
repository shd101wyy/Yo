# An unmet bound at a call to a user generic is reported at the callee's `where` and never names the call

**Severity:** S3 — the E0602 points at the generic's own `where(...)` clause with no note at the call that passed the wrong type; in a file with several calls the reader cannot tell which one failed

Found by GENERIC_CONTRACT_MODEL GCM-0a while checking where `Positive(bool)` is reported.

## Reproducer

`tmp/fixme.yo`:

```yo ignore
_NoHash :: struct(a : i32);
need :: (fn(generic(T : Type), x : T, where(T <: Hash)) -> T)(x);
main :: (fn() -> unit)({
  y := need(_NoHash(a : i32(1)));
});
export(main);
```

`yo check tmp/fixme.yo` (yo 0.2.83):

```text
error[E0602]: Type _NoHash does not implement required trait Hash.
  --> tmp/fixme.yo:2:47
  |
2 | need :: (fn(generic(T : Type), x : T, where(T <: Hash)) -> T)(x);
  |                                               ^^
help: run `yo explain E0602` for more information
```

Line 4, the call, appears nowhere. When the generic lives in `std/` the same failure is reported at
the user's call with a `raised here, inside the standard library` note
(`tests/cli-cases/std-bound-error-is-reported-at-the-user-call`), and a bounded type constructor
(`Positive(bool)` over `where(T <: Integer)`) is reported at the use.

## Root cause

The call-time bound check raises its error with the token of the callee's `<:` entry. The relocation
to the caller (`STD_RAISE_NOTE`, `src/evaluator/calls/function.yo`) applies only when that token is
inside `std/`, so for a user-module callee the error keeps the callee's position and no
`instantiated here` note is added.

## Fix direction

Report an unmet `where` bound at the call (the argument whose type solved the binder), with a note
at the callee's bound, for every callee, not only std ones. A test (cli-case) pins the rendering.

## Fixed

Fixed 2026-12-10 by EXTENSIBLE_DERIVE RF-1a (`v0288/rf1a`). `_reported_at_user_call`
(`src/evaluator/calls/function.yo`) relocates an E0602 raised at one of the callee's own `where`
entries (`_unmet_bound_reported_at_call`, read from the callee's `get_func_where_clause_exprs`) to the
call, with a note `required by this bound of `need`` at the `<:`; std callees keep their
`raised here, inside the standard library` note. A helper call a shape form wrote also names the field it
passes (`Type bool does not implement required trait Total: the shape form passes field `on` of `Line`
to `total_field`.`). Pinned by `tests/cli-cases/unmet-bound-of-a-user-generic-is-reported-at-the-call`
and `tests/cli-cases/shape-form-field-without-the-bound-is-reported-at-the-form`.
