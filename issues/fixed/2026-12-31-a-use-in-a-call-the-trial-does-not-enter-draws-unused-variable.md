# A local read only by the arguments of a call draws `unused variable`

**Severity:** S3

`yo check std/collections/hash-map.yo` (and `check ./std`) warned:

```text
warning: unused variable `owned`
     --> std/collections/hash-map.yo:1035:7
```

`owned` is read twice below, as an argument of `Self._free_buf(owned, …)` in the
generic `drop` of `HashMap`.

## Root cause

The unused-variable lint (`src/evaluator/exprs/begin.yo`) asked only whether an
identifier was EVALUATED through the variable (`was_read`). The definition-time
evaluation of a generic body does not evaluate the arguments of every call in
it: in that `drop` the calls on `Self` are left alone, silently, and a call that
fails in the trial is swallowed. So a read that stands only there was not seen.

## Fix

Before a local is warned about, the text of its block is asked whether it reads
the name (`_text_reads_name`): a value anywhere in the block, not the member
after a `.`, the label before a `:`, or what `:=`, `::` or `=` writes. A
shadowing inner name silences the warning too.

Test: `tests/cli-cases/check-no-unused-warning-for-a-use-in-a-call-not-entered`.
