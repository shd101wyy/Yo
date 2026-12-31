# `remove_dir_all` of a link deletes the files behind it

**Severity:** S1 (data loss: files outside of what a program removes are deleted; the documentation says "its target untouched")

In v0.2.97 and v0.2.98, on every platform. Found on 2027-01-01.

## Reproducer

```yo ignore
// target/keep.txt exists, and ./link is a symbolic link to target
io.await(remove_dir_all("./link", io))
```

On Linux `target/keep.txt` is deleted, the call answers "not a directory", and the link and the empty `target` stay.

## Root cause

`_remove_dir_all` (`std/fs/walker.yo`) walked its argument without asking whether it is a link, and reading a link as a
directory lists the target. A link inside the tree was right on Linux and macOS: `read_dir` says that it is a link, and the
walker does not enter one.

## Repair

The path is looked at without following it (`symlink_metadata`). A link is removed as a link, and nothing else. Rust documents
the same for `std::fs::remove_dir_all`: it "does not follow symbolic links and it will simply remove the symbolic link itself".

## The other places

`remove_dir_all` is the one recursive removal of `std` and `src`. The store of dependencies (`src/fetch.yo`), `yo version`
(`src/version-cache.yo`) and the toolchain (`src/toolchain.yo`) call it, so a version directory or a store entry that is a link
now goes as a link. `TempDir.remove` and its `Drop` are `rmdir`, and the shared cache removes files, one at a time.

In documents of their own:

- Windows, for a link **inside** the tree, repaired: `issues/fixed/2027-01-01-read-dir-on-windows-calls-a-link-a-file-or-a-directory.md`.
- Open, a directory that is swapped for a link during the removal: `issues/2027-01-01-remove-dir-all-can-be-raced-into-a-link.md`.

Tests: `tests/fs/fs-convenience.test.yo`, "remove_dir_all of a link …" (to a directory, broken, to itself) and "remove_dir_all of
a tree …" (out of the tree, broken, to an ancestor, two that name each other).
