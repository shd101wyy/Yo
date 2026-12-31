# `yo fix` edits one column early on the first line of a file that starts with a byte order mark

**Severity:** S2 — `yo fix` writes a wrong edit into the source, which then fails to check in a new way. Only line 1 of a file with a UTF-8 BOM.

- Filed: 2026-12-29. Reproduces on v0.2.93 and on develop `134cc8d470`.
- Status: fixed 2026-12-30 (v0.2.99). CLI case `fix-edits-line-one-of-a-file-with-a-bom`.

## Reproducer

```bash
printf '\xef\xbb\xbfr := { a : 1, b : 2 };\n' > tmp/fixme.yo
yo fix tmp/fixme.yo
cat tmp/fixme.yo
```

The first line becomes `r :=.. { a : 1, b : 2 };`: the dot of the E0007 repair is written one column to the left, once
per pass. Any repair on that line does the same; the missing-`;` repair turns `a :: i32(1)` into `a :: i32(1;)`.

```text
fix: tmp/fixme.yo:1:6: insert `.` before `{` to build a record
fix: tmp/fixme.yo:1:7: insert `.` before `{` to build a record
fix: tmp/fixme.yo has errors, but no machine-applicable repair was available — run `yo check tmp/fixme.yo` for the diagnostics
```

## Root cause

The lexer skips a leading BOM and counts rows and columns as if it were absent (`src/lexer.yo`), so a diagnostic's
column 0 is the first rune after it. `_apply_fixes_to_file` (`src/cli.yo`) splices the line as read from the file, where
the BOM is rune 0.

## Recommendation

In `_apply_fixes_to_file`, add one to the column of an edit on row 0 when the first line starts with U+FEFF.
