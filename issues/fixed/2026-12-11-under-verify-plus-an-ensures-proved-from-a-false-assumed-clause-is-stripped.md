# Under `verify+` an `ensures` proved from a false `assumed()` clause is stripped

**Severity:** S2 — in a module with `pragma(Pragma.VerifyOrAssert);`, a caller's `ensures` that the solver proves from a callee's `assumed()` clause loses its run-time assert even when that clause is false; the binary returns the wrong value (`f(1) = 1`, exit 0) where the same program without the pragma stops with `ensures failed` (rc 134). It needs an `assumed()` clause that is satisfiable, false and cannot run; the workaround is no pragma (runtime mode) or `Pragma.Verify`, which never strips an `ensures` assert.

- Filed: 2026-12-11, from probe A of [`VERDICTS-110`](../../plans/verdicts/VERDICTS-110-verify-surface-before-0-3.md) ("What was measured").
- Status: fixed 2026-12-12 by DEFAULT_ON_VERIFICATION step SE Generation A (branch `v0289/se`, v0.2.89). Reproduced with `yo 0.2.86` and Z3 5.1.0 on `origin/develop` `10b987a4d`.
- It is the residue of `issues/fixed/2026-11-13-a-contradictory-assumed-contract-makes-every-caller-proved.md`: S2's satisfiability probe catches a contradictory `assumed()` contract, and this one is satisfiable, so the probe passes it.

## Reproducer

`issues/repros/2026-12-11-under-verify-plus-an-ensures-proved-from-a-false-assumed-clause-is-stripped.yo`:

```yo
pragma(Pragma.VerifyOrAssert);
{ println } :: import("std/fmt");

g :: (fn(x : i32, ensures((x > i32(0)) ==> (r == i32(7))), assumed()) -> (r : i32))(x);

f :: (fn(x : i32, requires(x > i32(0)), ensures(r == i32(7))) -> (r : i32))(g(x));

main :: (fn() -> unit)({
  v := f(i32(1));
  println(`f(1) = ${v}`);
});
export(main);
```

`g`'s `ensures` is satisfiable (an `r` of 7 meets it) and false for its body (`g(1)` is 1). `f`'s `ensures` follows from it, so the solver proves `f`.

`yo compile <repro> -o /tmp/v110x && /tmp/v110x` (`yo 0.2.86`, Z3 5.1.0):

```text
f(1) = 1
```

rc 0. The same file with line 1 deleted (no pragma, `runtime` mode):

```text
ensures failed: r == i32(7) (at a_runtime.yo:6:51)
```

rc 134. `yo verify <repro>`:

```text
  assumed  fn@a_plus.yo:3 [verify+] — contracts assumed — body outside the verifiable subset (assumed()); contract satisfiable
  ok       fn@a_plus.yo:5 [verify+] — 1 obligation(s) proved; rests on assumed: fn@a_plus.yo:3
  n/a      fn@a_plus.yo:7 [verify+] — no contracts; body outside the verifiable subset: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (recursive logic function without a resolvable body))
verify: 1 ok, 1 assumed, 1 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous) — 1 queries, 1 cached (100%), 0 folded, 2 probe queries (2 cached), 0 ms
```

(The outputs name the probe's original file names, `a_plus.yo` and `a_runtime.yo`.)

## Root cause

The two erasures of a proving mode use different rules.

- Guard elision removes a guard only when its obligation is `elidable`: no unenforced assumption is on its path (SAFE_MODE_5B §5.1 rule 3). `record_elidable_guard_sites` (`src/verifier/driver.yo:1205`) reads `obl.elidable`, computed by the path test of `src/verifier/vc.yo:1613–1645`, and every callee `ensures` counts as unenforced (`vc.yo:7775–7778`).
- The `ensures` strip takes any `Proved` clause. `_proved_ensures` (`driver.yo:1138`) marks a clause proved when each exit's obligation for it proved, and `strip_proved_ensures_asserts` is called with those marks (`driver.yo:1524`). The path test is never consulted, so a proof that rests on an `assumed()` clause removes the assert.

`Pragma.Verify` does not show it only because strict mode never splices its `ensures` asserts in the first place (`src/evaluator/builtins/contracts.yo:4261`).

## Fix

DEFAULT_ON_VERIFICATION step SE Generation A (D14, v0.2.89):

- The strip runs only under `yo compile --proved-checks erase`; under the default `keep` no proof removes an assert, in any mode.
- Under `erase` the strip follows SAFE_MODE_5B §5.1, as guard elision does. `VcObligation.elidable` is computed for every obligation, not only for one with a guard site (`_emit`, `src/verifier/vc.yo`); `_proved_ensures` (`src/verifier/driver.yo`) takes a clause only when every exit's obligation for it is `Proved` and `elidable`, and only in an `ok` function. `f`'s clause rests on `g`'s `ensures`, a callee clause, which is always unenforced, so its assert stays.
- The table is mapped onto the body's asserts in splice order (`VerifyTask.ensures_spliced`, `_in_splice_order`): a proof-only clause has no assert, so clause N's proof never decides the assert of the clause after it.

Regression test: `tests/spec/fixtures/elision/ensures-assumed-kept.yo` is this reproducer with `// expect-run-fails: ensures failed: r == i32(7)`; `scripts/check-guard-elision.py` (the `guard-elision` CI job) builds it with `--proved-checks erase`, runs it, and passes only when it stops with that message. Before the fix the `verify+` strip removed the assert and the binary printed `f(1) = 1`.
