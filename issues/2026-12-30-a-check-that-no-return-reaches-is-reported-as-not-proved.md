# `--report`: a check in the arm of a clause that a `return` cannot take is `runs`, never `proved`

**Severity:** S3 (the report counts a check that no run can reach as not proved, so a correct function can never be proved in full; nothing wrong is accepted).

**Found:** 2026-12-30, while writing the tasks of the proved-arm pilot (`scripts/eval/proved`), with the released v0.2.97.

## Reproducer

```yo
take :: (
  fn(
    have : u32,
    want : u32,
    ensures(match(&r, .Some(left) => (left.* == (have - want)), .None => (want > have)))
  ) -> (r : Option(u32))
)({
  if(want > have, {
    return(.None);
  });
  .Some(have - want)
});
export(take);
```

`yo check take.yo --report`:

```text
take.yo:5:13: take: ensures: proved
take.yo:5:13: take: ensures: proved
take.yo:5:55: take: overflow: runs (no path was followed to it)
take.yo:5:55: take: overflow: proved
take.yo:11:14: take: overflow: proved
```

## Cause

An `ensures` is checked at each way out, and each copy of the clause has its own guards. At `return(.None)` the clause's `.Some` arm is not taken, so the walk never
gets to the subtraction in it, and the check keeps the answer it was made with, `CheckAnswer.Unreached` (`src/verifier/yir/gen.yo`), which `src/verifier/prove.yo` prints as
`runs (no path was followed to it)`. `tests/spec/report-fixtures.golden` has six such lines.

## Why it matters

The author can do nothing about it but write the clause without arithmetic in its arms. Under a rule that every check is proved (PROVED_BY_DEFAULT S7) such a
function would not build.

## What a fix has to keep

The walk already tells two cases apart (`CheckAnswer` in `gen.yo`): `NotAttempted`, where it gave up before the check on some path, and `Unreached`, where it did not and still
never came to it. Only the second may say `nothing to prove`; the first has to stay `runs`.
