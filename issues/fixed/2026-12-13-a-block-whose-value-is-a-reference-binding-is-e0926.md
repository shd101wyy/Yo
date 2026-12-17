# A block whose value is a reference binding is E0926 on the right of `:=` and of `=`

**Severity:** S2 — a valid program is rejected. A block that binds a call's reference, reads it and ends with it cannot be the value of a binding or of a re-point.

## Symptom

`issues/repros/2026-12-13-a-block-whose-value-is-a-reference-binding-is-e0926.yo` (develop `913dfa6b2`, also 0.2.87 and the P1b lane's build; VERDICTS-118 probes `i1`, `i2`, `b2`, `b2b`). The `:=` and the `=` both fail::

```yo ignore
w := {
  r := pick(&x, &y);
  assert((r.load >= i64(0)), "checked");
  r
};
```

```text
error[E0926]: `r` is a reference (`&World`): reading the value it refers to is spelled `r.*`
   --> i1.yo:14:5
help: write `r.*` where the value is only read in place (an operand such as `r.* == other`). Where it would be copied — a by-value parameter, a `:=` binding, a return — `World` is move-only (it is neither `Copy` nor `Clone`), so pass `r` itself to a `&World` parameter or read through it (`r.field`, `r.method()`).
```

`w := pick(&x, &y)` checks.

## Root cause

A block's tail is read as a value when the block is the right side of `:=` or `=`. The expectation that the binding is a reference does not reach the tail, so a bare reference binding there falls under E0926's kind 0, a read of a reference where a value is expected. This is the reference-tail case of VERDICTS-117's R-TAIL, and it belongs with P1b-1b: R-ASSIGN for reference-typed values (`plans/verdicts/VERDICTS-117-coro-yield-rebind.md`).

## Consequence for CV-1a

COROUTINES CV-1a cannot check `accepts` where a `yield` resumes by wrapping the `yield` in a block that binds the argument, checks it and ends with it: at a reference resume type that block is this error. The checks run at the resumption point instead, as the second argument of the `yield` the codegen emits after its label.

## Test

When P1b-1b lands: the repro runs and prints `2 2`. Add it to `tests/reference-bindings.test.yo` (or P1b-1b's test file) as a positive case.

## Fix

Fixed on develop by two v0.2.89 PRs, before this doc was closed: #2476 (`574b333d9`, "a block-local reference
tail") reads a block whose tail is its own reference binding as the reference, so the `:=` binds it; #2471
(`aadf733a3`, P1b-1a R-ASSIGN) re-points `q` to a block of references, checked as `t := {…}; q = t;`. On develop
`239c917dc` the repro prints `2 2`; the v0.2.88 seed still reports the E0926 above.

Test: "A block whose tail is a checked reference binding is the value of := and of =" in
`tests/origins/reference-read-rule.test.yo` (the repro, with asserts on both values).
