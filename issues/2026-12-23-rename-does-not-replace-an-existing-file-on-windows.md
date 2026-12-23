# `rename` does not replace an existing file on Windows, so a `yo.lock` that has to change cannot be written

**Severity:** S2 — on Windows std's `rename` fails where it succeeds on Linux and macOS, and every command that rewrites an existing `yo.lock` fails with it.

## Root cause

`__yo_async_renameat_op` (`src/codegen/async/runtime-io-windows.yo`) calls `_wrename`, which fails with `EEXIST`
when the new name exists. POSIX `rename` replaces an existing file. `save_lock_file` (`src/lock-file.yo`) writes
`yo.lock.tmp` and renames it over `yo.lock`, so it works only when there is no lock yet.

## Reproducer

Measured with v0.2.78 (`issues/fixed/2026-11-17-a-crlf-yo-lock-breaks-yo-install-on-windows-and-retries-self-poison.md`):

```text
yo: error: file or directory already exists        # a yo.lock.tmp is left behind
```

Measured again on `windows-latest` and `windows-11-arm` with a compiler that reads the lock correctly: in a project with one
path dependency and a `yo.lock`, adding a second one to `yo.toml` and running `yo install` gives

```text
yo: error: file or directory already exists
```

with rc 1, the old `yo.lock` and a `yo.lock.tmp` beside it. The same steps on Linux print
"Wrote yo.lock (2 package(s))." The way out is to delete `yo.lock` first.

## Fix shape

`MoveFileExW(wold, wnew, MOVEFILE_REPLACE_EXISTING)`, with the error mapped as elsewhere in that file. Check the
callers that rename a directory first (`src/fetch.yo` renames a store tree into place, and two processes may race
there): the flag does not replace a directory, and the error it gives then is another one.
