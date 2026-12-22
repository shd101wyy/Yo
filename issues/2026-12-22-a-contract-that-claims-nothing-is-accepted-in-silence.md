# A contract that claims nothing, or that no input meets, is accepted in silence

**Severity:** S3 — a missing diagnostic. No wrong code is generated: each clause is asserted as written. A reader, or an agent that wrote the function, takes a clause that says nothing for a specification.

**Found:** 2026-12-22, by the v0.2.92 verification audit; reproduced on lane `v92-k0` (PROOF_KERNEL K0).

## Reproducer

```yo
same :: (fn(x : i32, ensures(r == r)) -> (r : i32))(x);

no_input :: (fn(x : i32, requires((x > i32(0)) && (x < i32(0))), ensures(r == x)) -> (r : i32))(x);

main :: (fn() -> unit)({
  _ := same(i32(1));
});

export(main);
```

`yo check f.yo` from K0 on, rc=0, with no word about either function:

```text
check: f.yo — evaluator OK
```

v0.2.91 with a solver reports both, and in a package with a `spec-baseline.tsv` the first one fails the check:

```text
    error: ensures#0 (holds for any body): a trivial ensures claims nothing about the function, …
  contradictory  fn@f.yo:2 [verify+] — no input meets its requires, so its ensures holds for any body and every proof that uses it is void
```

v0.2.91 without a solver is silent too.

## Root cause

Both reports were solver queries: `probe_ensures_trivial` (`src/verifier/vc.yo`) asks whether an `ensures` holds for any body, and the `contradictory` outcome asks whether the `requires` clauses have a model. K0 takes the solver out of every build (`plans/backlog/PROOF_KERNEL.md` K-D2), so nothing asks. `yo check`'s `unchecked` report does not name such a clause either, because the clause runs.

At run time `r == r` never fails. An impossible `requires` fails at the first call, so a function that a test calls is caught there.

## Fix

- **Without a solver, in `yo check`:** report an `ensures` that is trivial by its form: it does not name the result, a `&mut` parameter or `old(...)`, or it compares an expression with an identical one (`==`, `<=`, `>=`) on a type whose equality is reflexive (not a float: `r == r` says there that `r` is not NaN). Constant folding also decides a clause over literals.
- **The general question** (a trivial `ensures` in disguise, a `requires` with no model) needs a proof. It returns with the kernel's search passes (PROOF_KERNEL K5, K6).

A cli-case with the reproducer covers the first part; it fails before that fix and passes after.
