# A generic function's clause that does not evaluate is dropped, and the function is reported `ok`

**Severity:** S1. This is a false proof: `yo verify` reports `ok — no obligations` for a function whose only clause is false. Nothing proved that clause, and under S6b's `erase` the run-time assert that catches it could be removed.

- Filed: 2026-12-12 by lane v88-gcm, from VERDICTS-114 finding 2 (F3), measured by the LH-2 lane on `v0288/lh2b`.
- Status: fixed with GENERIC_CONTRACT_MODEL GCM-4 (v0.2.88, lane v88-gcm). Test: `tests/spec/fixtures/negative/generic-subtrait-clause-unevaluated.yo`, and "a generic function's clause that does not evaluate is subset with the reason" in `tests/internal/verifier-generics.test.yo`.

## Reproducer

```yo
pragma(Pragma.Verify);

Sized2 :: trait(
  size : (fn(self : &Self) -> i64)
);
Growing :: trait(
  grow : (fn(self : &mut Self, ensures(self.size() == (old(self.size()) + i64(1)))) -> unit),
  where(Self <: Sized2)
);

claims_three :: (fn(generic(C : Type), c : &mut C, where(C <: Growing), ensures(c.size() == (old(c.size()) + i64(3)))) -> unit)({
  c.grow();
  c.grow();
});
```

`yo verify` before the fix:

```text
  ok       fn@…:11 [verify] — no obligations
```

On the seed (v0.2.87) the same function is `n/a — no contracts`.

## Root cause

A generic function's clauses are evaluated softly at its own types (`_soft_evaluated_for_verify`, `src/evaluator/calls/function-type.yo`), because an operator over a type variable may have nothing to resolve to. A clause that failed to evaluate was dropped from the task's `requires`/`ensures`. A flag recorded the failure but nothing read it. The task then went to the verifier with the clauses that were left. If no clause was left, the task was contract-less (`n/a`); if a walk was still made, it was `ok` with no obligations. Here `c.size()` reads `Sized2`'s member through the subtrait bound `C <: Growing`, which the definition cannot resolve yet, so the only clause was dropped.

## Fix

The first failure's error now rides the task (`VerifyTask.clause_failure`). The verifier driver reports such a task as `subset-error`: "a contract clause does not evaluate at the function's own types, so it cannot be proved: <error>". It does not walk the task, and does not report it `ok` or contract-less.

Reading a supertrait's member through a subtrait bound (`v114-probes/p3d`) is a separate item, v0.2.89 with LH-3.

The fix surfaced one fixture whose `ok` had been this hole: `tests/spec/fixtures/valid/generic-callee.yo`'s `pick`. Its `(result == a.*) || (result == b.*)` did not evaluate on an unbounded `T`. It now declares `T <: Eq(T)`, and its clause is proved. The `==`-under-`||` difference is filed as `issues/2026-12-12-a-spec-equality-on-an-unbounded-type-variable-is-not-bool-under-or.md`.
