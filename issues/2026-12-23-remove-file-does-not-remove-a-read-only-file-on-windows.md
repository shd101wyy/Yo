# `remove_file` and `remove_dir_all` fail on a read-only file on Windows

**Severity:** S3 — an error where Linux and macOS remove the file; clearing the read-only bit first avoids it.

## Reproducer

On Windows (`windows-latest` and `windows-11-arm`), a directory that holds a file with `FilePermission.readonly()`:

```yo ignore
io.await(remove_dir_all(&dir, io))
```

leaves the directory in place. Seen while testing `rename`: the directory of a run that had failed after it made
its file read-only could not be removed by the next run, whose `create_dir` then failed.

## Root cause

`__yo_async_unlinkat_op` (`src/codegen/async/runtime-io-windows.yo`) calls `_wunlink`, which refuses a file with
the read-only attribute. On POSIX the permission that counts is the directory's.

## Fix shape

Open the file with `DELETE` and set `FileDispositionInfoEx` (`FILE_DISPOSITION_FLAG_DELETE`, `_POSIX_SEMANTICS` and
`_IGNORE_READONLY_ATTRIBUTE`), with `_wunlink` as the fallback, as `__yo_win_rename` does for a rename. That form
also frees the name at once while another handle is open.
