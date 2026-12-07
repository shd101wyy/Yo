# `tests/async/fusion.test.yo` at the round-B base does not compile (any compiler rejects the batch)

**Severity:** S2 — the file fails `yo test` wholesale at the round-B base (`fdbfc1a77`,
`integ/v0285-b2-preview`): 0 of its 25 tests run. It is in the language suite develop's battery runs,
so the batch-2 union gate goes red on it unless a lane fixes it first.

- Filed: 2026-12-07 by lane v85-tryarm-wrap, while gating
  `issues/fixed/2026-12-06-a-try-in-a-cond-arm-drops-a-local-twice-when-a-sibling-arm-moves-it.md`.
  The failure is identical under the v0.2.84 seed, under the base's own stage-1 binary and under this
  branch's binary: not caused by that fix (codegen-only; the failing pass is the evaluator's variant
  inference). Status: open; root cause not isolated.

## The verbatim error (seed, base binary and fixed binary alike, rc 1)

```text
error: Failed to infer enum variant type.
   --> ./tests/async/.yo_selftest_batch_<pid>_1_0.yo:18:175
    |
 18 | _in_arm :: (fn(flag : bool, io : Io) -> Impl(Future(Result(i32, String))))((io.async)((io : Io) => begin(r := cond(flag => begin(x := try((io.await)(_checked(i32(10), io))), .Ok(x)), true => .Ok(i32(0))), r)));
    |                                                                                                                                                                               ^
help: name the enum: `MyEnum.Variant(...)`, annotate the binding: `(x : MyEnum) = .Variant(...)`, or return the value directly
yo: error: test: ./tests/async/fusion.test.yo — 0 of 25 tests in this batch ran: the batch failed to compile (exit != 0).
```

Test Summary: 25 failed / 25 total, every one "the batch failed to compile; this test did not run".

## What is known

- The file at the base was rewritten by the E-6b round-A commits `0af54483b` ("fusion's failures
  return as a `Result`"), `52b6bce36` and `14020cf07`; `origin/develop` (`222ebd066`) still carries the
  pre-rewrite file (`Impl(Future(i32, IoExn))`, two-argument `io.await`), which passes.
- The rejected construct is the fused wrapper `_in_arm`: `begin(r := cond(flag => begin(x :=
  try(io.await(...)), .Ok(x)), true => .Ok(i32(0))), r)` — a `cond` whose arm values are `.Ok(...)`
  inside a fused `begin` bound to `r`. The help's three escapes (name the enum, annotate the binding,
  return directly) all apply to the `.Ok(x)` the caret marks.
- Controls: the seed `yo test ./tests/async/fusion.test.yo --parallel 1` (YO_STD at the tree's std):
  rc 1, the error above. The base's own stage-1 binary (`integ-v0285-b2-dry`, built at `fdbfc1a77`):
  rc 1, byte-identical error and summary. This branch's binary: rc 1, identical.

## What is not known

Whether the E-6b rewrite compiled on its own branch tip and the round-A integration broke it (a merge
interaction with, for example, the AFA-5b `BoxFuture` inference changes), or the rewrite never gated
this file. Which evaluator rule rejects the `.Ok(x)` in that position was not read.
