# `remove_dir_all` deletes the files behind a link

**Severity:** S1 (data loss: files outside the tree that a program removes are deleted; the documentation says "its target untouched")

Found on 2027-01-01, from an internal test that fails on Windows (`compute_content_hash: a symbolic link in a tree is an error`).

## Reproducer

```yo ignore
// target/keep.txt exists, and ./link is a symbolic link to target
io.await(remove_dir_all("./link", io))
```

On Linux: `target/keep.txt` is deleted, the call answers "not a directory", and the link and the empty `target` stay.

On Windows also with a link **inside** the tree: a junction (`mklink /J`, which needs no privilege; npm and pnpm make them) is
walked into, and its target is emptied.

## Root cause

- `_remove_dir_all` (`std/fs/walker.yo`) walked its own argument without asking whether it is a link, and `read_dir` of a link
  lists the target.
- On Windows the directory reader (`src/codegen/async/runtime-io-windows.yo`) answered `DT_DIR` or `DT_REG` for every entry from
  `FILE_ATTRIBUTE_DIRECTORY` alone, so no entry was ever a link. The walker then had nothing to stop at. A tree with a link was
  also hashed as if the link were a file.

## Repair

- `remove_dir_all` of a link removes the link, as Rust's does.
- On Windows an entry whose reparse tag is a name surrogate (a symbolic link or a junction) is `DT_LNK`. Other reparse points,
  such as a file that a cloud drive has not fetched, stay what they look like.
- `unlink` of a link to a directory on Windows removes the link: `DeleteFile` refuses one, and `RemoveDirectory` takes the link
  and not what it names.

Test: `tests/fs/fs-convenience.test.yo`, "remove_dir_all takes a link to a directory away and leaves what it names", with a
junction on Windows.
