# An error starts in the middle of a line when both streams go to one file

**Severity:** S3

**Fixed** in v0.2.97 (`emit_rendered_text`, `src/diagnostics.yo`).

`yo check src > log.txt 2>&1` of a program with many files could write

```
check: src/inline/footnote.yo — evalerror[E0402]: Enum variant "Some_zz" not found in ?(*(T))
```

so a search for `^error` found nothing.

## Root cause

stdout is buffered when it is a file or a pipe, stderr is not. A full buffer is written wherever it ends, in the middle of a line, and the error came after that.

## Fix

stdout is flushed before an error is printed. The lines are then in the order in which they were made, too.
