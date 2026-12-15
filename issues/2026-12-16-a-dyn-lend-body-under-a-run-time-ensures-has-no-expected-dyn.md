# A `dyn(&v)` body under a run-time `ensures` has no `&Dyn` to name

**Severity:** S3 — a function returning `&Dyn(Trait)` whose body is `dyn(&place)` does not compile once it carries a
run-time `ensures`, even `ensures(true)`; the same function without the clause compiles. The workaround writes the body
as a place, `&self.c` through a `&Dyn` field, or drops the clause.

Found 2026-12-16 by lane `v90-ref-ensures` (Claude Opus 5.5) while testing
`issues/fixed/2026-12-15-a-reference-result-with-an-ensures-rejects-an-indexed-place-as-its-value.md`. The v0.2.88 seed
and the lane's stage 1 agree.

## Reproducer

```yo
Speak :: trait(speak : (fn(self : &Self) -> i32));
Cat :: struct(n : i32);
impl(Cat, Speak(speak : ((self : &Self) -> self.n)));
Zoo :: struct(c : Cat);
ret_dyn :: (fn(z : &Zoo, ensures(true)) -> &Dyn(Speak))(dyn(&z.c));
export(Speak, Cat, Zoo, ret_dyn);
```

`yo check`:

```text
error: `dyn(&v)` builds a `&Dyn(...)`, and the Dyn it builds is named by the type its position expects.
  --> dy2.yo:5:57
  |
5 | ret_dyn :: (fn(z : &Zoo, ensures(true)) -> &Dyn(Speak))(dyn(&z.c));
  |                                                         ^^^
help: pass it where a `&Dyn(Trait)` is expected, or annotate the binding: `(d : &Dyn(Trait)) = dyn(&v)`
```

A `&Dyn` result whose body is a place (`(&d.*)` over `d : &Dyn(Speak)`) compiles and runs under an `ensures`
(`tests/contracts-every-return.test.yo`, `pass_dyn`).

## Root cause

A `dyn(&v)` body is not rewritten to a projection's result node (decision 49: its fat pair is the reference result
already, `unsize_reference_mode`), so `wrap_function_body_with_contracts` (src/evaluator/builtins/contracts.yo) binds it
as `__yo_contract_ret_K := dyn(&z.c)`: a reference result's exit binding has no declared type, and `:=` gives its value
no expected type, from which `dyn(&v)` names the `Dyn` it builds.

## Fix direction

Give the exit binding of a reference result the declared result type as its value's expected type (the binding is the
result, so its value is expected at the result's type), and bind a `dyn(&v)` value as the reference it is, as
`_bind_contract_exit_reference` (src/evaluator/exprs/initialization-assignment.yo) binds a projection's result spine.

## Test

To land with the fix: the reproducer as a `tests/contracts-every-return.test.yo` row that calls `ret_dyn` and
dispatches through the result.
