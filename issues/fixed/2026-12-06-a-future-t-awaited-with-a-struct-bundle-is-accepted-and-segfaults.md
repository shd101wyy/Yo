# A `Future(T)` awaited with a struct bundle is accepted at check time and segfaults

**Severity:** S1 — a two-argument `io.await(f, b)` / `io.spawn(f, b)` whose future is typed `Future(T)` and whose bundle `b` is a struct of another layout passes `yo check` with no diagnostic, and the program crashes (SIGSEGV) where it awaits.

**Status: FIXED (2026-12-06).** Found by lane v85-e6b (ERRORS_AS_VALUES E-6b): once std's futures are
spelled `Future(T)`, `tests/async/effect-bundle.test.yo` ("a struct-bundled task awaits `sleep(d, ctx.io)`
with `ctx.io` as the bundle") expected the rejection and got none, and its batch crashed.

## Reproducer

```yo
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");
_SleepCtx :: struct(io : Io, n : i32);
main :: (fn(io : Io) -> unit)({
  io.await(sleep(Duration.from_millis(i64(1)), io), _SleepCtx(io : io, n : i32(7)));
});
export(main);
```

```text
$ yo check tmp/fixme.yo --std-path ./std; echo rc=$?
rc=0
$ yo compile tmp/fixme.yo --std-path ./std --optimize 2 -o /tmp/sb && /tmp/sb; echo rc=$?
rc=139
```

v0.2.84 (the seed) and a v0.2.85 tree built from it print the same. Before ERRORS_AS_VALUES E-6b spelled std's
futures `Future(unit, Io)` this was the rejection of
`issues/fixed/io-await-effect-arg-not-checked-memcpy-overflow.md`; E-6a gave `Future(T)` the meaning "the row
is `Io`", and the check did not follow.

## Root cause

`try_to_call_function_with_arguments`'s step 7c (`src/evaluator/calls/helper.yo`) compares the bundle
argument with the future's effect type by layout, but only when the future's `FutureTraitT` names exactly one
effect type. `Future(T)` names none, so an `Io`-row future took any struct bundle: codegen copied the bundle
into the future as the `Io` the body reads, and the body read its `io` through other bytes.

## Fix

A `Future(T)` now takes part in the check with the prelude's `Io` as its effect type (`_prelude_io_type`):
the bundle must be that `Io`, and a struct of another layout gets the existing diagnostic, with the
VERDICTS-68 hint that names the bundle's `Io` field.

## Verification

- Before the fix, with the seed and with the stage-1 binary of `ff6cb6be8`: the reproducer above, and
  `tests/async/effect-bundle.test.yo` fails ("Test failed with exit code 256").
- After the fix: the reproducer is rejected and `tests/async/effect-bundle.test.yo` passes; the run is recorded
  in the fixing PR's Verification section.
