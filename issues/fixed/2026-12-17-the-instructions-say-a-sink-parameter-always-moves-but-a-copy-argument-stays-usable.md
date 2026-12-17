# The instructions say a `sink(x) : T` parameter is "by value, always a move", but a `Copy` argument stays usable after it

**Severity:** S3 — documentation defect: `.github/instructions/yo-syntax.instructions.md` (and the `sink` rows of the
docs) taught a difference between `sink(x) : T` and `x : T` that the checker does not make.

- Filed: 2026-12-17 (v0.2.91 lane `remove-sink`). Found by the Hylo study
  (`~/Workspace/Yo-wt/v0273/fable/STUDY-2026-12-16-hylo.md`, H3, probes `s1`–`s3`).
- Fixed by deleting the mode: `sink(x) : T` is E0009 and the by-value `x : T` is the one consuming spelling
  (`VALUES_AND_OWNERSHIP.30-sink-deleted`, `plans/reference/VALUES_AND_OWNERSHIP.md` §3).

## Reproducer

With the v0.2.89 seed, `yo check` accepts both uses of `a` after the `sink` calls:

```yo
{ assert } :: import("std/assert");
take_sink :: (fn(sink(n) : i32) -> i32)(n);
take_plain :: (fn(n : i32) -> i32)(n);
main :: (fn() -> unit)({
  a := i32(1);
  b := take_plain(a);
  c := take_plain(a);
  d := take_sink(a);
  e := take_sink(a);
  assert((b + c + d + e) == i32(4), "sum");
});
export(main);
```

```text
check: s1.yo — evaluator OK
```

The same holds for a `derive(P, Copy, Clone)` struct. The instruction table's row read:

```text
| `sink(x) : T` | by value, always a move | the same type as `x : T` |
```

## Root cause

`consume_argument_for_parameter` (`src/evaluator/calls/helper.yo`) copies a bitwise-`Copy` argument into any by-value
parameter before it looks at the `sink` flag, and an explicit-copy argument is moved by every by-value parameter. The
flag decided only the remaining case, a value typed by an open type variable, which occurs in a generic body's
definition-time trial whose errors are swallowed. The "always a move" sentence dates from before the flip (decision 30),
when a plain parameter shared a still implicitly copyable kind and `sink` was the instruction to move it instead.

## Fix and test

The mode is deleted rather than the sentence corrected: one spelling per mode (decision 42's argument). `sink(x)` on a
parameter, a receiver, an `Fn(...)` slot or a closure parameter is E0009 naming `x : T`, and `yo fix <path> --sink`
rewrites a tree. The instruction table now has the one by-value row.

- `tests/parameter-modes.test.yo`, "the deleted spellings inout, own and sink are errors naming &mut and the by-value
  parameter": fails before (the `sink` signatures are accepted), passes after.
- `tests/cli-cases/a-sink-parameter-is-e0009`, `tests/cli-cases/fix-sink-rewrites-sink-parameters`.
