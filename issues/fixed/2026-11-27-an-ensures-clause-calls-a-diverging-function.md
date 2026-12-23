# An `ensures` clause that calls a contracted executable function is proved and its run-time check erased

**Severity:** S1 — `yo verify --strict` proves a caller's `ensures(r == 42)` that is false (the binary prints `7`): `wrong`'s `ensures` calls `spin`, a function that never returns, so the clause is proved under partial correctness, its run-time assert is erased, and `caller` assumes it.

**Status:** fixed by PR 1a of the plan (§8). **Found:** 2026-11-27 by the VERDICTS-91 probes (`p17`, `r17` in the coordinator's `probe-ghost/` scratch), reproduced on v0.2.80 with Z3 5.1.0. **Plan:** `plans/reference/SPEC_AND_PROOF.md` §2.1 (one of the seven false proofs).

## Reproducer

`issues/repros/2026-11-27-an-ensures-clause-calls-a-diverging-function.yo`:

```yo
pragma(Pragma.Verify);

spin :: (fn(x : i32, ensures(r > r)) -> (r : i32))({
  mut(i) := x;
  while(true, {
    invariant(true);
    i = i;
  });
  i
});

// The ensures clause is proved, so its run-time assert is erased; it calls a
// contracted executable fn that never returns.
wrong :: (fn(x : i32, ensures((spin(x) == spin(x)) && (r == i32(42)))) -> (r : i32))(x);

// The caller trusts wrong's ensures. `yo verify --strict` proves r == 42.
caller :: (fn(x : i32, ensures(r == i32(42))) -> (r : i32))(wrong(x));
```

`yo verify --strict issues/repros/2026-11-27-an-ensures-clause-calls-a-diverging-function.yo` exits 0:

```
  ok       fn@2026-11-27-an-ensures-clause-calls-a-diverging-function.yo:2 [verify] — 3 obligation(s) proved
  ok       fn@2026-11-27-an-ensures-clause-calls-a-diverging-function.yo:13 [verify] — 1 obligation(s) proved
  ok       fn@2026-11-27-an-ensures-clause-calls-a-diverging-function.yo:16 [verify] — 1 obligation(s) proved
verify: 3 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous)
```

`issues/repros/2026-11-27-an-ensures-clause-calls-a-diverging-function-run.yo` is the same program with a `main` that prints the result. `yo compile` reports every function except `main` as `ok`, and the binary prints `7`, which contradicts the proved the caller's `r == i32(42)` for every `x`:

```
$ yo compile issues/repros/2026-11-27-an-ensures-clause-calls-a-diverging-function-run.yo -o run && ./run
7
```

## Root cause

The same rule as the ghost binding (`issues/fixed/2026-11-27-a-ghost-binding-calls-a-diverging-function.md`), for a clause. Walking `spin(x)` inside `wrong`'s `ensures` assumes `spin`'s `ensures(r > r)`, which is `false`, so `wrong`'s clause is proved; a proved clause's run-time assert is erased, so the program never evaluates `spin(x)`, and `caller` assumes `r == 42` from `wrong`'s contract.

The missing rule: a specification (a `requires`, `ensures`, `invariant` or `decreases` predicate) may not call a contracted executable function, except in a `law`'s clauses, which nothing can cite (`plans/reference/SPEC_AND_PROOF.md` §4.2, diagnostic 9).

This is not a bug to patch alone: each of the seven false proofs of `plans/reference/SPEC_AND_PROOF.md` §2.1 is an executable-code rule applied to erased code.

## Fix

PR 1a of `plans/reference/SPEC_AND_PROOF.md` §8. A `requires`/`ensures` clause is a specification, and a specification may not call a function that has a contract (§4.2); only a `law`'s clauses may, because a law's proof obligation covers that use. The call is E0928 (E_SPEC_CONTEXT_CALL). `tests/spec/fixtures/valid/ensures-call-in-and.yo` and `ensures-imported-callee.yo`, the existing clauses of this shape, now state their claim as a `law`. The reproducer now fails evaluation, so `yo verify --strict` exits 1:

```text
error[E0928]: 'spin' has a contract, so its body is not its meaning, and a specification cannot call it: the contract holds only for runs that return, and nothing runs a specification. Use a ghost_fn, or remove the contract; a law can state claims about 'spin'
   --> issues/repros/2026-11-27-an-ensures-clause-calls-a-diverging-function.yo:14:32
   |
14 | wrong :: (fn(x : i32, ensures((spin(x) == spin(x)) && (r == i32(42)))) -> (r : i32))(x);
   |                                ^^^^
```

**Changed 2026-12-22 (VERDICTS-129 item 5):** since PROOF_KERNEL K0 a clause is asserted at run time and nothing is erased, so the call is allowed in a clause that runs. The clause is never proved from the callee's contract: the program is `tests/spec/fixtures/valid/ensures-calls-contracted.yo` now, and `wrong` and `caller` are `runtime-checked`, never `ok`. What follows is the test of the first fix.

Test: `tests/spec/fixtures/negative/ensures-calls-contracted.yo` (this program; the tree binary rejects it, v0.2.80 accepts it), checked by `tests/internal/verifier-ghost.test.yo` "an ensures clause cannot call a contracted function (E0928)".
