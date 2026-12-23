# `std/spec/refine.yo` says "a plain `T` does not coerce silently", and it does

**Severity:** S3 — a documentation defect: the module's documentation promises a check that no build performs. A plain `i32`, and the literal `0`, are accepted at a `NonZero(i32)` parameter with exit code 0.

**Status:** OPEN. Found 2026-12-23 (`plans/backlog/BLOOD_ADOPTION_CANDIDATES.md` §8 F2, probe `p4c`). Whether the behaviour should change is a design question, filed beside this one: `issues/questions/2026-12-23-should-a-refinement-be-checked-where-a-value-becomes-refined.md`. This document is about the sentence.

## Reproducer

`issues/repros/2026-12-23-std-spec-refine-says-a-plain-value-does-not-coerce-silently-and-it-does.yo`:

```yo
{ println } :: import("std/fmt");
{ NonZero, check_non_zero } :: import("std/spec/refine");

half :: (fn(num : i32, denom : NonZero(i32)) -> i32)(num + denom);

// std/spec/refine.yo's module doc: "a plain `T` does not coerce silently".
main :: (fn() -> unit)({
  z := i32(0);
  a := half(i32(10), z);
  b := half(i32(10), i32(0));
  c := match(
    check_non_zero(i32(2)),
    .Some(d) => half(i32(10), d),
    .None => i32(0)
  );
  println(`${a} ${b} ${c}`);
});
export(main);
```

## Output

A stage 1 of develop (reports `yo 0.2.92`), std of `825a73e626`, 2026-12-23:

```text
contracts: 1 clause(s) unchecked — nothing checks them at run time, and no command proves them in this release
  fn@issues/repros/2026-12-23-std-spec-refine-says-a-plain-value-does-not-coerce-silently-and-it-does.yo:4 refine#1
check: issues/repros/2026-12-23-std-spec-refine-says-a-plain-value-does-not-coerce-silently-and-it-does.yo — evaluator OK
```

rc 0. Both `half(i32(10), z)` and `half(i32(10), i32(0))` are accepted. The module documentation (`std/spec/refine.yo`, its first code block) shows `check_non_zero` as the way in and comments it "Construction paths — a plain `T` does not coerce silently".

## Root cause

The sentence dates from 2026-09-18 (#753, "V6 task 3 slice 3"), when a call site's `refine#N` was an obligation the solver discharged or refuted in a verify-mode build. Since PROOF_KERNEL K0 (v0.2.92) no build runs a solver, a `logic` predicate does not run, and the obligation is counted `unchecked`. `docs/en-US/FORMAL_VERIFICATION.md` says so ("nothing checks either at run time. Each refined parameter is counted `unchecked`"); the std module's own documentation was not brought along.

## Fix direction

Reword the comment in the module documentation to what holds: a plain `T` is accepted at a refined parameter and the obligation is counted `unchecked`; `check_non_zero` and its siblings are how a program checks at run time today. If the question beside this document is decided as it recommends, the sentence becomes true for a compile-time constant and is reworded again then.

## Test

None can fail before a rewording. `scripts/check-doc-blocks.py` keeps the example parsing; the repro's output is the evidence.
