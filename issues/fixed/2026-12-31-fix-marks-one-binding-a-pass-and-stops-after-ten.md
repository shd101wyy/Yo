# `yo fix` marks one binding a pass and gives up after ten

**Severity:** S3

A file with more than ten written bindings that lack `mut` (E0917) is still
broken after `yo fix`: the evaluation stops at the first E0917, so a pass
repairs one, and there are ten passes. `issues/fixed/` holds no larger repro:
`tests/cli-cases/fix-marks-every-written-binding-of-a-file` has twelve.

## Repair

Under `yo fix` an E0917 that has a repair is recorded and the evaluation goes
on (`set_mut_repairs_collect`, `src/evaluator/utils.yo`), so one pass marks
every binding of the file. `check` and `compile` still stop where they did.
Two writes of one binding make one edit.
