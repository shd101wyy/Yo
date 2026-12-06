# An inherited trait contract is not asserted at run time, and `verify+` says it is

**Severity:** S1: a false proof. A trait member's `requires`/`ensures` that an implementation inherits (declares no clause of its own) never runs, in any mode. `verify+` still reports "(verify+ fallback: the runtime assert stays)" for it, and a verified caller proves facts from it: the `f2` program below is "3 obligation(s) proved" and stops with a division by zero.

**Status:** fixed (lane v84-fix-inhens, 2026-12-05). Found by the Fable probes `v04`, `v04b`, `v04c` and `f2` of `LEXICAL_HANDLERS` §7.5 (the lexical-handlers design's prerequisite LH-0b). This is VERDICTS-96's F8 class with a different exit.

## Reproducer

`tmp/fixme.yo` (the `v04b` probe):

```yo
{ println } :: import("std/fmt");
Clock :: trait(
  now : (fn(self : &Self, floor : i64, ensures(t >= floor)) -> (t : i64))
);
Broken :: struct(at : i64);
impl(Broken, Clock(now : (fn(self : &Self, floor : i64) -> (t : i64))(self.at)));
// The same wrong body with the contract written on the impl method.
Broken2 :: struct(at : i64);
impl(Broken2, Clock(now : (fn(self : &Self, floor : i64, ensures(t >= floor)) -> (t : i64))(self.at)));
main :: (fn() -> unit)({
  b := Broken(at : i64(1));
  println(`inherited, static call: ${b.now(i64(100))}`);
  c := Broken2(at : i64(1));
  println(`declared, static call: ${c.now(i64(100))}`);
});
export(main);
```

Observed with v0.2.83 (`yo compile tmp/fixme.yo -o fixme && ./fixme`):

```text
inherited, static call: 1
ensures failed: t >= floor (at v04b_static.yo:9:68)
```

The implementation that repeats the clause stops; the one that inherits it returns `1` for a floor of `100`. The same holds through `&Dyn(Clock)` (`v04`: prints `d 1`, exit 0), for a `requires` (an inheriting `ratio(den)` called with `0` returns), for an implementation written as a closure literal (`now : ((self, lo) -> self.at)`) and for a trait's `?=` default.

Under `pragma(Pragma.VerifyOrAssert);` (`v04c`), `yo compile` reports

```text
  subset   impl-inherits@v04c_verifyplus.yo:12:now [verify+] — cannot verify: parameter outside the integer/bool/array subset
           (verify+ fallback: the runtime assert stays)
```

and the binary prints `d 1` and exits 0. The `f2` probe: a `verify+` module whose `impl(i32, Clock(now : …))` body is outside the subset and returns `0`, and

```yo ignore
share :: (fn(clock : i32, total : i64, requires(total >= i64(0)), ensures(r <= total)) -> (r : i64))({
  d := clock.now(i64(1));
  (total / d)
});
```

`yo verify` reports `ok fn@f2/main.yo:22 [verify+] — 2 obligation(s) proved` (the divisor is at least 1 by the inherited `ensures`), and `share(i32(0), i64(10))` stops with

```text
integer division or remainder by zero (at f2/main.yo:25:10)
```

## Root cause

The run-time asserts are spliced into a function literal's body by `wrap_function_body_with_contracts` (`src/evaluator/builtins/contracts.yo`) when the literal is applied (`try_to_implement_function_by_function_type`, `src/evaluator/calls/function-type.yo`), from the clauses registered under the literal's own `fn(...)` type expression. An `impl` member's literal is evaluated by the trait entry (`_c3_eval_colon_pair` and the generic-impl twin in `src/evaluator/values/impl.yo`) before the member is registered, and its own type carries no clause, so nothing is spliced.

The trait's clauses reached the member only afterwards, in `register_impl_inheritance_task`: in `verify`/`verify+` target modules it planted them under the member's FuncVal id (so dispatch callers assume them) and registered a synthetic `impl-inherits@…` task proving the body. That task's `subset` outcome printed the `verify+` fallback line, but there was no assert to fall back to. In `runtime` mode nothing at all happened. A closure literal (`(self, lo) -> …`) and a `?=` default got the trait's clauses copied through their expected type's `origin_id` (`src/evaluator/values/anonymous-function.yo`), and the closure path never splices.

## Fix

An implementation owes its trait member's contract whether or not it repeats it. The trait entry (both impl paths) and the trait's `?=` default now set `EvalContext.inherited_contract` (`src/evaluator/context.yo`: the trait member's clauses, its parameter names and return label, and the node id of the one literal being evaluated) around the member's evaluation:

- a `fn(...)` literal that declares no clause registers the trait's clauses under its own fn type before the splice reads them, exactly as if written there, so the entry asserts, the assert on every `return` (E-0b), the FuncVal's tables and the literal's own verify task all carry them;
- a closure literal wraps its body with them too, and registers them under its FuncVal id in place of the copied trait nodes. No verify task proves a closure's body, so its `ensures` asserts stay even in `verify` mode.

The clauses are fresh nodes spelled with the literal's names: a trait parameter is renamed to the literal's parameter at the same position, and the trait's return label to the literal's own when it names one (`inherited_contract_clauses`). The variance task recognizes these nodes as inherited and skips the reflexive implications. Only the target literal inherits: a literal nested in its body has another node id.

`verify+` now reports the implementation's own task (the subset failure keeps the asserts, which now exist), and `f2` stops with `ensures failed: t >= floor` before the division.

## The shape that cannot inherit

A member bound to a named function that declares no clause (`impl(i32, Clock(now : now_impl))`) is not a literal the trait entry evaluates, so it cannot inherit: its body is shared with its direct callers. That shape is rejected with E0633. The named function declares the contract itself, or the member is written as a literal (`issues/fixed/2026-12-05-a-trait-member-bound-to-a-clause-less-named-function.md`).

## Tests

- `tests/cli-cases/contracts-runtime-inherited`: eight programs, each compiled and run. An inheriting implementation called statically, through `&Dyn(Clock)`, from a `where(H <: Clock)` function, with an inherited `requires` under a renamed parameter, as a closure literal, as a `?=` default, and the `f2` shape under `verify+`: each stops at its contract's assert (before the fix all but one ran on, and `f2` divided by zero). An implementation that repeats the clause stops as before.
- `tests/contracts-inherited.test.yo`: implementations that keep the inherited contract run through each way of calling them, with renamed parameters, a renamed or absent return label, an early return and a default; a named function that declares the contract implements its member, and one that declares none is rejected, for a concrete and a generic `impl`.
- `tests/internal/verifier-trait-variance.test.yo`: the `verify+` report names the implementation's own task.
