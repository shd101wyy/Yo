# The tests leg of `scripts/yir-lower-all.sh` runs for hours and counts nothing

**Severity:** S3 — a check of the lowering that cannot pass. No program is affected, and CI runs the `src` and the `std` leg only.

**Found:** 2026-12-30, by a run of all three legs over batch 3 of v0.2.97. **Status:** fixed on 2026-12-30.

## Reproducer

```bash
YO=<yo> bash scripts/yir-lower-all.sh --only tests
```

It ran for three hours and ended with

```text
FAIL tests: no `[yir]` count was printed: the knob reached no builder
```

One small test file shows it in seconds. `YO_YIR=survey yo test two.test.yo` prints lines of the walks (`[yir] open by …`) and no count. `YO_YIR=survey yo check two.test.yo` prints the counts (`[yir] lowered: 1271`).

## Root cause

`cli_main` prints the counts (`_print_yir_counts`, `src/cli.yo`) when a command has ended. `yo compile` does not end there: `_finish_cc_plan` replaces the process with a fresh image of `yo` that runs the C compiler (`__cc-plan`), and the counts die with the old image. Only a compile that fails, or that runs no C compiler (`--skip-c-compiler`), printed them. `yo test` compiles each batch in such a child. With `YO_CC_IN_PROCESS=1`, where nothing is replaced, the counts come out.

The script's message is wrong too: the knob did reach the builder.

`yo check` cannot take the place of `yo test` here. It does not evaluate the bodies of tests: over a file whose test adds an `i32` to a `bool` it says `evaluator OK`, where `yo test` reports E0601.

## Fix

- `_finish_cc_plan` prints the counts before the exec, beside the warnings, which had the same problem. Each batch's process prints its own, and the script adds them up.
- The script runs one small test file first and stops the leg when that prints no `[yir] lowered:`.

Test: the CLI case `yir-counts-are-printed-before-the-c-compiler-runs`.
