# `yo fix --future-io-row` reports token positions 0-based

**Severity:** S3 — the tool's two newest reports point one line and one column early (`main.yo:12:0` for a `test(...)` written at line 13, column 1), where every other `fix:` line is 1-based, so the reader is sent to the line above the site.

Filed 2026-12-06 by lane v85-e6b (ERRORS_AS_VALUES E-6b), which added the two
reports (`1cd734e82`, `802d043eb`) and saw their positions while recording
their cli cases. **Status: OPEN.** The coordinator assigned the fix to the lane
`v0285/fixeav-tool` (round B), together with
`issues/2026-12-06-yo-fix-errors-as-values-emits-the-future-io-row-forms-e-6b-retires.md`.

## Reproducer

A scratch copy of
`tests/cli-cases/fix-future-io-row-reports-a-test-body-whose-trial-evaluation-fails/fixture`,
with the stage-1 binary built from `802d043eb`:

```bash
rm -rf <scratch> && mkdir -p <scratch>
cp -r tests/cli-cases/fix-future-io-row-reports-a-test-body-whose-trial-evaluation-fails/fixture/. <scratch>/
cd <scratch>
yo fix main.yo --future-io-row --std-path <tree>/std
```

```text
fix: future-io-row: <scratch>/main.yo:12:0: the trial evaluation of test "a body whose trial evaluation fails" fails here (Variable "no_such_function" not found.); nothing after that point is evaluated, so an await or spawn there is left as it is; rewrite it by hand
fix: future-io-row: made 3 edit(s) in 1 file(s)
yo: error: fix: future-io-row: 1 site(s) need a hand edit; see above
```

rc=1. The test is written at line 13, column 1 of the fixture:

```text
13: test("a body whose trial evaluation fails", {
14:   a := io.await(tick(io), io);
15:   _ := no_such_function();
16:   b := io.await(tick(io), io);
17:   _h := io.spawn(tick(io), io);
18:   _ := (a + b);
19: });
```

The other report has the same defect, on
`tests/cli-cases/fix-future-io-row-reports-an-await-in-an-arm-no-evaluation-reaches/fixture`
(`yo fix main.yo --future-io-row`, same binary):

```text
fix: future-io-row: <scratch>/main.yo:15:14: an `await` inside an arm no evaluation reaches (a compile-time condition selects another arm, or this one is false at compile time); rewrite it by hand
```

The await is `io.await(...)` on line 16 of that fixture; the token the report
prints, the `.` of the method call, is at column 15.

## Expected

`main.yo:13:1` and `main.yo:16:15`: the 1-based row and column every other
`fix:` line prints (`src/main.yo` prints `(lit.row + usize(1))` and
`(lit.col + usize(1))`; the tool's own other report counts its row with
`_fr_row_of`, which is 1-based).

## Root cause

`src/fix-future-io-row.yo` prints a token's `row` and `column` raw in the two
interpolated report lines, the unreached-arm loop and the failed-trial loop:

```text
${u_file}:${u.row.to_string()}:${u.column.to_string()}: an \`${u.method}\` inside an arm …
${bad_file}:${bad.row.to_string()}:${bad.column.to_string()}: the trial evaluation of test …
```

A token's `row` and `column` are 0-based (the raw `12:0` above is line 13,
column 1); every other report adds one before printing them.

## Fix

Add `usize(1)` to the four.

## Test

The two cli cases keep only the message after the position (`opts`:
`stdout_keep_match` starts at "the trial evaluation of test" and at "an
`await` inside an arm"), so their goldens pass before and after the fix. With
the fix, start each case's `stdout_keep_match` at the position, so that the
golden pins `main.yo:13:1` and `main.yo:16:15`: recorded before the fix the
same golden would pin `12:0` and `15:14`.
