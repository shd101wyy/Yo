# The written-spec verdict of a one-line definition depends on which other files are checked in the same run

**Severity:** S3 — `yo check` of a directory reports a function that `yo check` of its own file accepts. Nothing is miscompiled; a gate fails on a function the change under test did not touch.

**Status:** FIXED 2026-12-25. The verdict no longer asks a walk: a function is its own definition by the form of its body (`body_is_a_definition`, E0953, #2733), and `probe_spec_transparent` is deleted (`issues/fixed/2026-12-25-the-verifier-report-calls-a-one-expression-definition-unspecified.md`). The cause below was not established before the probe went.
**Found:** 2026-12-22 by the `v92-ua-a` lane, on `src/codegen/constants.yo` at `19f356df55` (branch `v0292/ua-a-r2`), a file that lane had not changed.

## Reproducer

At `19f356df55`, with the published v0.2.91:

```bash
yo check src/codegen/constants.yo --std-path ./std   # rc=0
yo check ./src --std-path ./std                      # rc=1, 263 of 264 files pass
```

The one finding of the second command (a stage 1 built from develop reported the same function at the lane's earlier commit):

```text
error: _c_is_none_1 has no written spec: it returns a value or takes a `&mut` parameter, states no ensures that counts, is not read as its definition, and no trait specifies it; write an ensures, or add the line `src/codegen/constants.yo	_c_is_none_1` to <package>/spec-baseline.tsv
```

The function was `_c_is_none_1 :: (fn(o : &Option(AnyError)) -> bool)(o.is_none());`. `src/module-manager.yo` has a private function of the same name over `Option(ExprInfoTable)`, which neither command reports.

## Cause

Not established. The verdict "read as its definition" comes from `probe_spec_transparent` (`src/verifier/vc.yo`), asked by `src/verifier/driver.yo`. The function's text is the same in both runs, so the probe reads something the rest of the run decides. The two functions with one name, and `Option(AnyError).is_none` being instantiated first by another file, are the candidates; neither was tested.

## Workaround

The function states `ensures(r == o.is_none())`, so the verdict is not asked for it.
