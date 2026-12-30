# `yo kernel check --axioms` refuses every export of Lean's core, over an axiom that nothing uses

**Severity:** S2 — the check that PROOF_KERNEL §10 plans for Mathlib (`--axioms propext,Quot.sound,Classical.choice`) refuses any export that holds `Init`, so it can never pass

**Status:** fixed (v0.2.98). Found 2026-12-30 by the early trial of step K3
([`KERNEL_LEAN_CORE_TRIAL.md`](../../plans/backlog/KERNEL_LEAN_CORE_TRIAL.md)).

`Init.Prelude` declares the axiom `sorryAx`. An export of a whole module holds every constant of it, so it holds that
declaration too. In the exports of `Init`, `Std` and `Lean` (Lean 4.38.0-rc1) no other declaration names it: no
term record in any of the files is the constant `sorryAx`.

```text
$ leanexport Init.Prelude > prelude.ndjson
$ yo kernel check prelude.ndjson --axioms propext,Quot.sound,Classical.choice
refused: prelude.ndjson: line 61725, sorryAx: an axiom that is not in the allowed list
```

Without `--axioms` the file is accepted, and `sorryAx` is listed with the other three.

## Cause

`_declare` in `src/kernel/driver.yo` judges an axiom where it is declared (`AxiomNotAllowed`). It does not ask whether a
later declaration uses it.

## What not to do

`--axioms propext,Quot.sound,Classical.choice,sorryAx` passes, and says nothing any more: a theorem proved by
`sorry` would pass with it.

## The fix

`src/kernel/axiom-use.yo` walks the type and the value of each declaration before it is judged, and marks the axioms that they
name. A declaration that names one outside the list is refused, so nothing that passes needs a mark of its own. The
report lists the axioms that nothing uses on a line apart.

- A string or byte-array literal uses the constants it is made of, though its term names none of them: the kernel compares only
  the types of some, so an axiom can stand in the place of `UInt8.ofNat`.
- `Session`, which the prover opens on its slice, refuses an unlisted axiom where it is stated, as before: a term that it judges
  later could name it.

Tests: `tests/internal/kernel-check.test.yo` ("axioms: …", "a theorem that uses a theorem …", "the report tells …") and the
cli-cases `kernel-check-axiom-names` and `kernel-check-forged-prelude`.
