# `yo kernel check --axioms` refuses every export of Lean's core, over an axiom that nothing uses

**Severity:** S2 — the check that PROOF_KERNEL §10 plans for Mathlib (`--axioms propext,Quot.sound,Classical.choice`) refuses any export that holds `Init`, so it can never pass

**Status:** open. Found 2026-12-30 by the early trial of step K3
([`KERNEL_LEAN_CORE_TRIAL.md`](../plans/backlog/KERNEL_LEAN_CORE_TRIAL.md)).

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

## A fix

Declare an axiom that is not in the list, and mark it. A declaration that names a marked one, or that names a
declaration marked for that reason, is what the list refuses. The report then says "declared and used by nothing:
`sorryAx`". The mark needs one bit for each constant, and a walk over the constants of each type and value, which the check
visits anyway. Its tests: an unused axiom beside a list that lacks it (accepted), one used directly, one used through a
second theorem, and one used only in a type (refused all three).
