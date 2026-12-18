# `Array(u32, n).fill(…)` in a compile-time body fails with "Expected compile-time value for "mu"", a prelude local

**Severity:** S3 — no other way builds a compile-time array of computed length, and the failure names a variable of the prelude's `fill`, not anything in the user's program, with no error code.

- Filed: 2026-12-17 from the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §8, F3). The missing code is the same defect as `issues/2026-12-17-expected-compile-time-value-got-runtime-value-has-no-error-code.md`; this doc is the gap that exposes it. Reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.
- Status: open.

## Reproducer

`tmp/fixme.yo` (probe `c1.yo`):

```yo
{ assert } :: import("std/assert");
squares :: (fn(comptime(n) : usize) -> comptime(Array(u32, n)))({
  mut(t) :: Array(u32, n).fill(u32(0));
  mut(i) :: usize(0);
  while(comptime(i < n), {
    t(i) = (u32(i) * u32(i));
    i = (i + usize(1));
  });
  return(t);
});
TABLE :: squares(usize(16));
lookup :: (fn(i : usize) -> u32)(TABLE(i));
main :: (fn() -> unit)({
  assert(lookup(usize(3)) == u32(9), "3*3");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (the kebab-case file-name warning is left out):

```text
error: Expected compile-time value for "mu".
Got runtime value. Please consider using ":=" instead of "::":
(MaybeUninit(Self).new)()
     --> tmp/mojo/c1.yo:5:26
     |
   5 |   mut(t) :: Array(u32, n).fill(u32(0));
     |                          ^

note: raised here, inside the standard library
     --> /home/yiyiwang/Workspace/Yo-wt/v91-studies/std/prelude.yo:7521:9
     |
7521 |     mut(mu) := MaybeUninit(Self).new();
     |         ^^
```

Probe `c1b.yo` (a table written as a literal, then edited by a comptime function) checks clean, so a comptime array can be built from a literal but not from a computed length.

## Root cause

`Array.fill` (`std/prelude.yo:7521`) builds its result through `MaybeUninit(Self).new()` into a runtime local `mu`. Called from a compile-time body, the evaluator has no compile-time value for `mu`, and `fill` is not a compile-time function. The prelude's own comment says this `fill` replaced a compile-time-only one (`std/prelude.yo` above `:7500`: "the comptime-only `fill` it replaces"), so a compile-time caller lost the constructor when the run-time capability was added.

## Fix direction

Either a compile-time constructor (`Array(T, N).fill` evaluable under CTFE, for example through a `comptime` `while` that assigns each element as `c1b` does, or a builtin), or an explicit error that names `fill` and says it is not available at compile time. The uncoded message is the other issue's fix.

## Test

Lands with the fix: the program above as a row in `tests/comptime.test.yo` (`TABLE(3) == 9`), or, if `fill` stays run-time only, a `tests/cli-cases/` case whose golden names `fill`.
