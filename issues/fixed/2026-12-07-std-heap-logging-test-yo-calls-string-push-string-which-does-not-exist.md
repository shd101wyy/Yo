# `std/heap/logging.test.yo` calls `String.push_string`, which does not exist

**Severity:** S2 — `yo check ./std --std-path ./std` fails on the round-B base (`fdbfc1a77`,
`integ/v0285-b2-preview`): 196/197 files, rc 1. A gate every develop push runs (and the batch-2 union
will) is red on a file no language change should have touched.

- Filed: 2026-12-07 by lane v85-tryarm-wrap, found running the wrap-up gates of
  `issues/fixed/2026-12-06-a-try-in-a-cond-arm-drops-a-local-twice-when-a-sibling-arm-moves-it.md`
  (that fix is codegen-only and `yo check` runs no codegen; the v0.2.84 seed fails the same file with
  the same error, so the defect predates this branch).
  **Status: FIXED (2026-12-07).**

## Reproducer (`std/heap/logging.test.yo`, added whole by `43d2352b0`, ZIG_STYLE_ALLOCATORS A1 piece 3)

```yo
/// `LEVEL|target|msg`, built the way `_Recorder` builds a row.
_row :: (fn(l : log.Level, target : &String, msg : &String) -> String)({
  mut(out) := l.to_string();
  out.push_str("|");
  out.push_string(target);
  out.push_str("|");
  out.push_string(msg);
  out
});
```

`String` has `push_str : (fn(self : &mut Self, s : &str))` (`std/string/string.yo`); no `push_string`
exists in this tree or in the v0.2.84 seed's std. `git grep -w push_string -- std src` finds only these
two call sites (lines 17 and 19).

## The verbatim error

`yo check std/heap/logging.test.yo --std-path ./std`, v0.2.84 seed and a stage-1 binary of
`v0285/fix-try-arm-drop` alike, rc 1:

```text
error[E0610]: No method "push_string" on String: the type has no field or method with that name. `out` is a String; its payload str has no field or method named `push_string` either.
Receiver slot types probed: String, &String, &mut String, &&String.
   --> std/heap/logging.test.yo:17:6
```

In a full `check ./std` run the error prints under another module's line (`check: std/encoding/csv.yo
error[E0610]: …` and then `— evaluator OK`): the test body's failed trial is recorded and resurfaces
when the walk reaches `std/encoding/csv.yo`, while `std/heap/logging.test.yo`'s own invocation prints
no verdict. Standalone, `std/encoding/csv.yo` is clean (rc 0) and `std/heap/logging.test.yo` fails —
the failing file is the one the error's position names.

## Root cause

`43d2352b0` wrote `push_string` (taking the `&String` arguments directly) beside correct `push_str`
calls; no `push_*` twin of that name and signature has ever existed in `std/string`. Nothing on that
branch ran `yo check ./std` (the A1 piece landed through the round-A integration, whose base
`fdbfc1a77` carries the broken file).

## What a fix looks like (written while the doc was open)

Not fixed here (outside this lane's scope; `std/` is frozen for the branch). The two calls spell what
`push_str` takes once the argument is a `str`: `out.push_str(target.*.as_str())` and
`out.push_str(msg.*.as_str())` — the exact spelling is the owning lane's or the coordinator's
fix-forward call.

## Fix

Round A's union fixes the file before this row is picked (its integration commit "the allocator catalog logging test takes
`log.Sink` parameters as `&str` and passes its rows as plain literals"): `_row` and `_Recorder`'s `write_line` take `&str`
where P-2 (STD_RUST_ALIGNMENT) made `log.Sink`'s member take them, the two calls are `push_str(target)` and `push_str(msg)`,
and the four `_row(...)` calls in the test bodies pass plain string literals — a template literal does not fit a `&str`
parameter in a `yo test` batch
(`issues/2026-12-07-a-template-literal-that-fits-a-str-parameter-in-check-fails-in-a-yo-test-batch.md`).

## Verification

The seed's `yo check std/heap/logging.test.yo --std-path ./std`: rc 0. The union's stage 1: `yo check ./std` 197/197 and
`yo test std/heap/logging.test.yo` 4 passed.
