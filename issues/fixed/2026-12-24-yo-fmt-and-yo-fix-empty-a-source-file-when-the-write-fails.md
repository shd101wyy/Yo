# `yo fmt` and `yo fix` empty a source file when the write fails

**Severity:** S2 — a full disk (or a quota, or a file-size limit) turns a source file into an empty one; the text is lost unless it was committed

**Status: OPEN.** Found 2026-12-24: the disk filled up during `yo fix ... --unsafe-wraps`, and `tests/asm-operands.test.yo` was left with 0 bytes.

## Reproducer

```bash
printf 'x   ::   i32(1);\nexport(x);\n' > a.yo
bash -c "trap '' XFSZ; ulimit -f 0; yo fmt a.yo"
wc -c a.yo
```

```
file too large
0 a.yo
```

The error also names neither the file nor the command.

## Root cause

Both commands rewrite a file with `write_string` (`std/fs/file.yo`), which opens it with `File.open(path, .Write)`. That truncates the file before the first byte is written, so a `write_all` that fails leaves it empty. `yo fmt`, every `yo fix` migration and `yo unsafe-report --write-baseline` write this way.

## Fix

Write the new text to a temporary file in the same directory, with the old file's permissions, and rename it over the original after `write_all` and `close` succeed; on a failure remove the temporary file and report the path. One helper in `src/`, used by every command that rewrites a file of the user's.
