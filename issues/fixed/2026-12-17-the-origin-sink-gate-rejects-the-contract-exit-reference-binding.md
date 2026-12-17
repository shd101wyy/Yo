# The origin-sink gate rejects the contract exit binding of a reference result

**Severity:** S3 (CI gate: develop's `Origins corpus … (G-A, G-B, G-E)` job is red; the compiler is unaffected)

## Symptom

On develop `2849db18a` (v0.2.90's chain), the `G-E sink grep gate` step fails:

```text
  FAIL src/evaluator/exprs/initialization-assignment.yo:1112: `local_borrow_register` called from `_bind_contract_exit_reference`, not a binding site (add it to `bind`)
origin sinks: 1 problem(s)
```

## Root cause

#2514 ("a function returning a reference or a `&mut` holder compiles under a run-time `ensures`") added `_bind_contract_exit_reference`. It binds the exit name `r` of `-> (r : &T)` as a reference and registers its loans directly: the parameters the result may point into, frozen read-only over the clauses and up to the binding's read at the exit.

`scripts/check-origin-sinks.sh` allows `local_borrow_register` only from the binding sites in its `REGISTRARS` list. The new site was not added. The v0.2.90 union gate did not run this script, so CI was the first to see it.

## Fix

The exit binding is a binding form that registers its own entry, like a projection's result binding. `REGISTRARS` now lists `_bind_contract_exit_reference`, and the comment above the list names it. Routing the exit binding through `bind` would not fit: `bind` registers a holder's loans from an initializer expression, and this binding has no initializer. Its loans are the result origin's parameters.

## Test

The gate itself: `bash scripts/check-origin-sinks.sh` fails before the fix and prints `origin sinks: ok` after it (CI `G-E sink grep gate`).
