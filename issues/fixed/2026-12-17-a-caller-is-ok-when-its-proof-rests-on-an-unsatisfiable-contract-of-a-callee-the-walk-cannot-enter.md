# A caller is `ok` when its proof rests on an unsatisfiable contract of a callee the walk cannot enter

**Severity:** S2 — in a `verify+` module `yo verify` and `yo check` report a caller `ok` (and strip its asserts) whose
only proof is a callee's `ensures` no result can meet; the callee's own kept assert still stops the program at run time,
so no wrong value escapes, but the report says "proved" for a false claim.

Found 2026-12-16 by the Fable Whiley/Why3 study (`p10`, finding 1, WY3), re-measured 2026-12-17 by lane `v91-d14w`
with the stage 1 of `011ba0ca2` (base `ad2f6e172`, the v0.2.90 integration chain) and Z3 5.1.0.

This is `issues/fixed/2026-11-13-a-contradictory-assumed-contract-makes-every-caller-proved.md` with `assumed()`
replaced by a body the walk cannot enter. S2 of `plans/backlog/DEFAULT_ON_VERIFICATION.md` fixed that issue with two
probes, and both are scoped to `assumed()` callees only.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.VerifyOrAssert);

// A contracted callee whose body the walk cannot enter (a range `for`), with an
// ensures no result can meet. Nothing proves it; it is asserted at run time.
oracle :: (fn(x : i32, n : usize, ensures(r > x, r < x)) -> (r : i32))({
  mut(acc) := x;
  for(usize(0) .. n, k => {
    acc = (acc + i32(1));
  });
  acc
});

// The caller's claim is false, and is proved from the callee's contract.
bad :: (fn(x : i32, ensures(r == i32(42))) -> (r : i32))(oracle(x, usize(3)));
```

`yo verify tmp/fixme.yo --std-path ./std`, rc 0:

```text
  subset   fn@tmp/fixme.yo:4 [verify+] — cannot verify: for over something other than an ArrayList variable
           for(usize(0) .. n, k => begin(acc = (acc + i32(1)), ()))
           (verify+ fallback: the runtime assert stays)
  ok       fn@tmp/fixme.yo:13 [verify+] — 1 obligation(s) proved
verify: 1 ok, 0 assumed, 0 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 1 subset-error (0 of the ok vacuous; 1 of 2 functions covered; 0 trivial, 0 unprobed, 0 restated) — 1 queries, 1 cached (100%), 0 folded, 3 probe queries (3 cached), 23 ms
verify: harness OK
```

`yo check tmp/fixme.yo --std-path ./std` prints the same two lines and exits 0. In a `Pragma.Verify` module the
callee's `subset` outcome already fails the build, so only `verify+` (what S6a makes the default) is silent.

## Root cause

The call probe (`call-feasible`) is emitted only after a call to an `assumed()` callee: `_record_callee_fact`
(`src/verifier/vc.yo`) guards it with `has_func_assumed_body(fid) || has_func_assumed_body(base_fid)`, and
`_fill_assumes` (`src/verifier/driver.yo`) lists only `_is_assumed_callee` callees under `rests on assumed:`. The contract
probe (`contract-sat`, `_probe_assumed_contract`) runs only for `assumed()` tasks. A callee whose body is outside the
subset (`subset`, `outside-subset`), `unproven`, or a dependency's function (D10: its contracts are the consumer's
assumptions) is the same kind of premise: nothing in the run proves its `ensures`, yet the caller's obligations assume
it after the call, and an unsatisfiable `ensures` proves every later goal on the path.

D17 (D14 item 2a, widened) does not cover it: a clause the callee cannot run at run time already fails the callee in
`verify+` (no fallback). The residue is a runnable clause, which is why the binary is safe and only the report is wrong.

## Proposed fix

WY3 of the study: run the contract probe for every contracted function this run does not prove, and the call probe
after every call to one; an `ok` line gains `rests on unproved: …` beside `rests on assumed: …`. About one small-budget
query per such call. The vc layer does not know at emit time whether the callee will be proved (tasks run in parallel),
so either the probe is emitted for every contracted callee and the driver runs only those whose callee's outcome is not
`ok` (a post-pass over `_run_call_probes`, before the strip pass reads the verdicts), or the probe runs for every
contracted callee (one query per call in every `verify+` module, measured before choosing). Not fixed in `v91-d14w`:
neither is small, and neither is on D17's code path.

## Test

To land with the fix: `tests/spec/fixtures/negative/unwalked-contradictory-callee.yo` (the reproducer above) and a case
in `tests/internal/verifier-assumed.test.yo` expecting `bad` `infeasible` (its `ensures#0` `INFEASIBLE`, the callee
`fn@…:4`), and `yo verify` exiting 1; plus a `valid/` twin with a satisfiable contract of an unwalked callee whose caller
stays `ok` and names the callee under `rests on unproved:`.

## Fix (lane `v91-s6a`, DEFAULT_ON_VERIFICATION S6a piece 1)

Both of WY3's probes now reach every contract the run does not prove, by the first option above:

- `_record_callee_fact` (`src/verifier/vc.yo`) emits the `call-feasible` probe after every contracted call, not only
  after a call to an `assumed()` callee. The driver runs the probes after every task has an outcome
  (`_run_deferred_call_probes`, `src/verifier/driver.yo`): only those whose callee did not end `ok`, or is not in the
  run (a dependency's function), and it repeats until no outcome changes, since a probe that answers `unsat` makes
  its function `infeasible` and its own callers' probes due. A call to an `ok` callee sends no query.
- The contract probe (`contract-sat`) runs for every contracted function that did not end `ok`
  (`_probe_unproved_contracts`); `unsat` is `contradictory`, a failure in every mode.
- A contracted body the walk cannot enter is the passing outcome `runtime-checked` in `verify+` (D11a §2.4 item 6),
  and an `ok` line names the contracts the run did not prove under `rests on run-time checked: …` (JSON
  `runtime_checked`), beside `rests on assumed: …`.

The tests are the ones listed above: `tests/spec/fixtures/negative/unwalked-contradictory-callee.yo` (the
reproducer: `oracle` is `contradictory`, `bad` is `infeasible` by it, `yo verify` exits 1) and the valid twin
`tests/spec/fixtures/valid/unwalked-callee-is-runtime-checked.yo` (`grow` is `runtime-checked`, `uses` stays `ok`
and names it), each a case in `tests/internal/verifier-assumed.test.yo`.
