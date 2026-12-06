# A verified caller does not see the contract an implementation in a `runtime`-mode module inherits

**Severity:** S3: a lost proof, sound. The caller's function stays unverified (`outside-subset`); nothing false is proved.

**Status:** fixed with `issues/fixed/2026-12-05-an-inherited-trait-contract-is-not-asserted-at-run-time.md` (lane v84-fix-inhens, 2026-12-05): same root cause. Found by the Fable probe `f1` (`plans/backlog/LEXICAL_HANDLERS.md` §8, "Found while probing").

## Reproducer

`tmp/f1/lib.yo`, a `runtime`-mode module:

```yo
Clock :: trait(
  now : (fn(self : Self, floor : i64, ensures(t >= floor)) -> (t : i64))
);
impl(i32, Clock(now : (fn(self : i32, floor : i64) -> (t : i64))(i64(self))));
export(Clock);
```

`tmp/f1/main.yo`:

```yo ignore
pragma(Pragma.Verify);
{ println } :: import("std/fmt");
{ Clock } :: import("./lib.yo");
share :: (fn(clock : i32, total : i64) -> i64)({
  d := clock.now(i64(1));
  (total / d)
});
main :: (fn() -> unit)({
  println(`share ${share(i32(0), i64(10))}`);
});
export(main);
```

`yo verify tmp/f1/main.yo` (v0.2.83):

```text
  n/a      fn@f1/main.yo:5 [verify] — no contracts; body outside the verifiable subset: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (recursive logic function without a resolvable body))
```

The trait's `ensures(t >= floor)` is the implementation's contract, but the call `clock.now(i64(1))` sees a callee without one.

## Root cause

A clause-less implementation got the trait's clauses only from `register_impl_inheritance_task`, which returns at once unless the implementation's own module is a `verify`/`verify+` target. In a `runtime`-mode module nothing was registered under the implementation's FuncVal, which is what a verified caller's call reads (`_callee_call_term`).

## Fix

The fix of the S1 above: a literal implementing a trait member registers the trait's clauses under its own fn type when it is evaluated, in every mode, so its FuncVal carries them wherever it is called from (and its body asserts them). `share` now proves its divisor nonzero, and the binary stops with `ensures failed: t >= floor` inside the implementation.

## Tests

- `tests/internal/verifier-trait-variance.test.yo`, "a verified caller sees the contract an implementation in a runtime-mode module inherits" (`tests/spec/fixtures/negative/trait-inherit-cross-module.yo` with `trait-inherit-runtime-impl.yo`).
- `tests/cli-cases/contracts-runtime-inherited`, `cross-module-caller.yo`.
