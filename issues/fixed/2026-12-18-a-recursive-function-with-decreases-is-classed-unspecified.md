# A recursive function with `decreases` is classed `unspecified`

**Severity:** S3 — D11a's spec pass read a written `decreases` as a contract, so a recursive function with no contract, which its callers read as its definition, was never `transparent`: it was classed `unspecified`, and in a package with a `spec-baseline.tsv` it would fail unless a line named it.

- Filed: 2026-12-18, by the `v91-s6a` lane, from Fable's verdict on S6a's Q12 (`~/Workspace/Yo-wt/v0273/fable/VERDICTS-S6A-Q11-14.md`, probe `q12-class.yo`).
- Status: fixed on `v0291/s6a`. Introduced by S6a piece 1 (D11a's classes), never released.

## Reproducer

`tests/spec/fixtures/valid/decreases-recursive-transparent.yo`:

```yo
halves :: (fn(n : u32, decreases(n)) -> u32)(
  cond(
    (n == u32(0)) => u32(0),
    true => halves(n / u32(2))
  )
);

uses :: (fn(n : u32, ensures(r == halves(n))) -> (r : u32))(halves(n));
export(halves, uses);
```

`yo verify --format json` reported `halves` with `"spec_class": "unspecified"`, though `uses` proves through its definition.

## Root cause

`_classify_specs` (`src/verifier/driver.yo`) asked `no_contract` with `t.decreases_expr.is_none()`, and D6's `contract_less` did the same. A `decreases` is an obligation (Q12: one nothing checks at run time, so it fails unless proved), not a contract; "has a contract" is `requires`, `ensures` or a refined parameter everywhere else (`vc.yo`'s `has_contract`, D6 §2.1).

## Fix

Both sites drop the `decreases` test, so there is one definition of "has a contract". Test: `tests/internal/verifier-assumed.test.yo` ("a recursive function with decreases and no contract is classed transparent").
