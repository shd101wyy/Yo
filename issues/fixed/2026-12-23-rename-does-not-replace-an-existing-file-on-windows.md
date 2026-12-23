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

## Who else it stopped

Every user of std's `rename` goes through that one function (read from the source):

- `yo.lock` (`save_lock_file`), above.
- The answer of the check for a newer release (`write_latest_release`, `src/version-cache.yo`), written beside
  `latest.json` and renamed over it. The caller ignores an error, so on Windows the first answer stayed there for
  ever and a later command asked the network again.
- `src/fetch.yo` and `src/version-cache.yo` rename a directory to a name that does not exist. They worked, and still do.

The build stamps and `yo.toml` are written in place, with no rename.

## Fix

`__yo_win_rename` opens the old name and calls `SetFileInformationByHandle` with `FileRenameInfoEx` and its
replace, POSIX and ignore-read-only flags. `MoveFileExW` with `MOVEFILE_REPLACE_EXISTING` is the fallback where the
file system has no POSIX form (FAT, some network shares). The raw answers of both, on `windows-latest` and on
`windows-11-arm` (0: renamed; 5: access denied; 32: sharing violation; 145: directory not empty; 267: not a directory):

| Rename | POSIX form | `MoveFileExW` |
| --- | --- | --- |
| a file over a file | 0 | 0 |
| over a file that is open with delete sharing (Yo's `File.open`) | 0 | 5 |
| over a file that is open without it (the C runtime's `open`) | 32 | 5 |
| over a read-only file | 0 | 5 |
| over a running program | 5 | 5 |
| a file over a directory | 5 | 5 |
| a directory over a file | 267 | 0, the file is lost |
| a directory over an empty one | 0 | 5 |
| a directory over a full one | 145 | 5 |

So only the POSIX form behaves like `rename(2)`. What still differs from it: a target that is open without delete
sharing, or a program that is running, is refused (`PermissionDenied`). A file over a directory is reported as
`IsADirectory`, and a rename to another volume as `CrossDeviceLink`; `_wrename` moved a file from `D:` to `C:`
(measured on both runners), which is a copy and a delete, not one step.

The new name is read as `_wrename` reads it (measured on both runners, with the source in another directory than the
working directory, to a new name and over an existing file): `sub/new.txt`, `sub\new.txt`, `./sub/../new.txt`,
`../up.txt`, an absolute path with `..` and forward slashes, `\dir\new.txt` and `C:sub\new.txt` all name the file they name
elsewhere; the relative ones count from the working directory, never from the directory of the file that moves. A new name of 363 characters is taken with the `\\?\`
prefix and refused without it, by both. That refusal is error 206, now `NameTooLong`.

Tests: "rename replaces an existing file, also while it is open", "rename replaces a read-only file", "rename
keeps files and directories apart", "rename reads a relative new name from the working directory" and "rename to a name
that is too long is NameTooLong" (`tests/fs/dir.test.yo`), the runtime text in
`tests/internal/uring-runtime.test.yo`, and the CLI case `add-a-second-dependency`.
