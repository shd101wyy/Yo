# `yo fmt` and `yo fix` empty a source file when the write fails

**Severity:** S2 — a full disk (or a quota, or a file-size limit) turns a source file into an empty one; the text is lost unless it was committed

**Status: FIXED** in v0.2.94. Found 2026-12-24: the disk filled up during `yo fix ... --unsafe-wraps`, and `tests/asm-operands.test.yo` was left with 0 bytes.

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

`rewrite_file` (`src/rewrite-file.yo`) writes the new text to a temporary file in the same directory, flushes it, gives it the old file's permission bits and renames it over the old one. When a step fails it removes the temporary file, and the error names the file: ``cannot write `a.yo`: file too large; the file was not changed``. A symbolic link is written through, and a file that may not be written is not replaced.

Every command that rewrites a file of the user's uses it: `yo fmt`, `yo fix`, `yo add`, `yo remove`, `yo install` and `yo update` (`yo.toml`, `yo.lock`), `yo version pin`, and `yo unsafe-report --write-baseline`.

## Test

`tests/cli-cases/a-failed-write-keeps-the-old-file`, under a file-size limit of 0.
