# An observer whose implementation calls an impure function gives a false proof through a bound

**Severity:** S1: `yo verify` reports `ok` for a function whose `ensures` fails at run time. An observer read through a bound is an uninterpreted function of the receiver (OB2), so `c.count() == c.count()` is proved, while the `count` of `Steps` returns a different value on each call.

Found by VERDICTS-114 (`plans/verdicts/VERDICTS-114-lh2-observer-definition.md`, finding 1, probe P1) on `v0288/lh2b` `7503156f8`, before OB2 reached `develop`.

## Reproducer

`tmp/fixme.yo` (`tests/cli-cases/an-observer-calling-an-impure-function-is-e0637/fixture/impure-observer.yo`):

```yo
pragma(Pragma.Verify);
{ println } :: import("std/fmt");

Counter :: trait(
  count : (fn(self : &Self) -> i64),
  tick : (fn(self : &mut Self, ensures(self.count() == (old(self.count()) + i64(1)))) -> unit)
);

(mut(g_next) : i64) = i64(0);
next :: (fn() -> i64)({
  g_next = (g_next + i64(1));
  g_next
});

Steps :: struct(n : i64);
impl(
  Steps,
  Counter(
    count : (fn(self : &Self) -> i64)(next()),
    tick : (fn(self : &mut Self) -> unit)({
      self.n = (self.n + i64(1));
    })
  )
);

same :: (fn(generic(C : Type), c : &C, where(C <: Counter), ensures(r == true)) -> (r : bool))(
  c.count() == c.count()
);

main :: (fn() -> unit)({
  (s : Steps) = Steps(n : i64(3));
  println(`same: ${same(&s)}`);
});
export(main);
```

`yo verify tmp/fixme.yo` on `v0288/lh2b` `7503156f8`:

```text
  n/a      fn@p1-impure-observer.yo:12 [verify] — no contracts; body outside the verifiable subset: unbound runtime name 'g_next'
  n/a      fn@p1-impure-observer.yo:21 [verify] — no contracts; body outside the verifiable subset: parameter outside the integer/bool/array subset
  subset   fn@p1-impure-observer.yo:22 [verify] — cannot verify: parameter outside the integer/bool/array subset
           begin((self.n) = ((self.n) + i64(1)), ())
  ok       fn@p1-impure-observer.yo:28 [verify] — 1 obligation(s) proved
  n/a      fn@p1-impure-observer.yo:32 [verify] — no contracts; body outside the verifiable subset: call to an uncontracted, untyped callee
```

`same` (line 28) is `ok`, and the built program stops at `ensures failed: r == true`.

## Root cause

E0637 (`reject_observer_member_form`, `src/evaluator/builtins/contracts.yo`) checked only the form of an observer's implementation: it looked for a fixed list of call heads (`_spec_forbidden_calls`: a loop, an assignment, `return`, `panic`, `assert`). It did not look at what the body calls. `next()` is one expression, so `count` passed, although `next` assigns a module-level `mut`. OB3 of `plans/backlog/LEXICAL_HANDLERS.md` §7.4 asks for more: every callee on SPEC_AND_PROOF §4.2's list. The signature test was also too wide: a member with a `&mut` parameter or a `unit` result could be an observer.

## Fix

- `_note_trait_member_observer_facts` (`src/evaluator/types/trait.yo`): an observer's signature also has no `&mut` parameter and a result other than `unit`.
- `reject_observer_member_form` walks the evaluated body (`_observer_body_violation`). It rejects a loop, an assignment, an early exit, `panic`, `assert`, `unsafe(...)`, and a read of a module-level `mut` binding. Each call must be one of:
  - an operator, a field read, or a value former;
  - a `logic` function;
  - the list model's `len`, `is_empty` or `get` on an `ArrayList`;
  - an observer read through a bound;
  - a function without a contract whose body passes the same check, transitively.

  A function with a contract, a function value, an `extern` function and an unresolved callee are rejected.
- A callee of another module is judged under `check` by a memo that `summarize_function_bodies` (`src/evaluator/effects/mutation-summary.yo`) takes with the other body summaries while the module's ExprInfo table is alive. A generic `impl`'s member is evaluated only at its specializations, so its names resolve in the `impl`'s environment.
- `yo explain E0637` lists what an observer may call and no longer says "calls without a contract".

## Tests

- `tests/cli-cases/an-observer-calling-an-impure-function-is-e0637`: the reproducer fails `yo check` with E0637 at the call of `next`. Before the fix it loaded. The same case checks two observers that load: one calls a helper of another module, and one is a generic `impl`'s member that calls a contract-free helper.
- `tests/internal/verifier-trait-variance.test.yo`:
  - E0637 for a read of a module-level `mut` (`tests/spec/fixtures/invalid/observer-reads-module-mut.yo`);
  - E0637 for `unsafe(...)` (`observer-unsafe.yo`);
  - E0637 for a contracted callee behind a contract-free one (`observer-contracted-callee.yo`);
  - E0637 for a generic `impl`'s observer that calls an impure function (`observer-generic-impl-impure.yo`);
  - `tests/spec/fixtures/valid/observer-calls.yo` (a contract-free helper and a list read) loads and proves.
