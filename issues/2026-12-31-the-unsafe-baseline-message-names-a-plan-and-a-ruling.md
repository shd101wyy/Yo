# The unsafe-baseline message names a plan step and a ruling no reader can look up

**Severity:** S3 — `yo build` prints `(RV-1, VERDICTS-112)` to a user whose module gained an unsafe function, and `yo unsafe-report --write-baseline` writes the same words into the user's file.

**Found**: 2026-12-31, reading `docs/en-US/MEMORY_SAFETY.md`, which quotes the message.

## Symptom

```text
error: the unsafe functions of 1 module(s) rose above the unsafe baseline (RV-1, VERDICTS-112):
  src/main.yo: 2 unsafe function(s), /home/me/app/unsafe-baseline.tsv allows 0
```

The first line of a written `unsafe-baseline.tsv` is
`# The unsafe functions of this package, per module (RV-1, VERDICTS-112): <module>\t<count>.`

`RV-1` is a step of a plan and `VERDICTS-112` a ruling in `plans/verdicts/`. A package outside this
repository has neither.

## Root cause

The text itself: `src/build-runner.yo` (`the unsafe functions of … rose above the unsafe baseline`) and
`src/unsafe-report.yo` (the header of the written file).

## Fix

Not written. Drop the parenthesis in both, re-record the cli-case goldens that hold the
message, and take it out of the quoted message in `docs/en-US/MEMORY_SAFETY.md` and
`docs/zh-CN/MEMORY_SAFETY.md`.
