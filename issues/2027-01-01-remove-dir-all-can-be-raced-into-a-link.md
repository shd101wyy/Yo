# `remove_dir_all` can be raced into a link

**Severity:** S2 (another process that can write in the tree can have files outside of it deleted, with the rights of the one that
removes; without such a process nothing happens)

## What happens

`_remove_dir_all` (`std/fs/walker.yo`) works with paths. It lists the whole tree first and removes it afterwards, deepest entry
first. Between the look at an entry and the use of its path, somebody else can put a link in place of a directory:

- before it is listed, `read_dir` opens the path with `O_DIRECTORY` and without `O_NOFOLLOW`, so the target is listed and removed;
- after it is listed, each `unlink` of `tree/sub/file` follows a `sub` that has become a link.

It matters where one program cleans up a directory that others can write in, as a privileged service that empties `/tmp`. Rust had
the same fault, CVE-2022-21658.

## State

`openat` and `unlinkat` relative to an open directory are **not** used. `std/sys` has both, with a directory's descriptor, on Linux
and macOS (`std/sys/file.yo`, `std/sys/dir.yo`), and `std/libc/fcntl` has `O_NOFOLLOW`. The runtime of Windows takes no
descriptor there.

## Fix shape

On Linux and macOS: open each directory with `openat(parent, name, O_NOFOLLOW | O_DIRECTORY)`, read it from that descriptor, and
remove its entries with `unlinkat` on it. On Windows: a handle opened with `FILE_FLAG_OPEN_REPARSE_POINT`, and the removal by
handle.
