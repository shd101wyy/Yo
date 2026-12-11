# A `T(<literal>)` operand of an operator on a `T` value is not reported (E0634)

**Severity:** S3 — a missing diagnostic: `x != T(0)` under `T <: Integer` is accepted although `T(...)` on a type variable is E0634 by rule, while `(x % T(4)) == T(5)` reports only `T(5)`, so the error a user sees depends on where the literal sits

**Found:** 2026-12-11, while fixing GCM-3's (#2410) test fallout.

## Reproducer

`tmp/fixme.yo`:

```yo
f1 :: (fn(generic(T : Type), x : T, where(T <: Integer)) -> bool)(x != T(0));
C :: (fn(comptime(T) : Type, where(T <: Integer)) -> comptime(Type))(refine(T, logic((fn(x : &T) -> bool)((x.* % T(4)) == T(5)))));
main :: (fn() -> unit)({
  _a := f1(i32(1));
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (stage 1 of 2f2a11692) reports one site:

```text
error[E0634]: `T(...)` constructs a value of the type variable `T`, and no trait provides a constructor
  --> tmp/fixme.yo:2:123
```

That site is `T(5)`. `T(0)` in `f1` and `T(4)` are not reported.
`plans/backlog/GENERIC_CONTRACT_MODEL.md` makes every `T(...)` on a type variable E0634 ("`T(0)` on a type
variable is an error whose help writes `T.from_int_literal(0)`"), and GCM-3 reports every site of a body.

## Root cause

Not pinned. The likely cause is GCM-3's overload-candidate trial. A site recorded while a `Call` tuple's
candidates are tried on clones is rolled back (`gbc_mark`, `gbc_rollback_to` in
`_trial_call_overload_candidate`, `src/evaluator/calls/function.yo`), and the real call may reuse the argument
it already evaluated, so the argument's site is never raised again. The census recorded the same reach gap
before GCM-3 (the plan's "Reach" paragraph: `x > T(0)` prints the `>` and not the `T(0)`).

## Status

Open. A fix flags `T(...)` sites that `check ./std` and the tests accept today (for example
`tests/spec/fixtures/valid/spec-alias-generic.yo`'s `NonZero` and `Positive`). Land it with their migration,
which waits on `issues/2026-12-11-the-verifier-encodes-a-from-int-literal-divisor-at-the-wrong-bit-width.md`.
