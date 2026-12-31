# `read_dir` on Windows calls a link a file or a directory, so `remove_dir_all` empties what a junction names

**Severity:** S1 (data loss: files outside the tree are deleted; read from the code on 2027-01-01, not run yet)

## What happens

The directory reader (`src/codegen/async/runtime-io-windows.yo`) answers `DT_DIR` or `DT_REG` from `FILE_ATTRIBUTE_DIRECTORY`
alone. No entry is ever a link, neither a symbolic link nor a junction (`mklink /J`, which needs no privilege; npm and pnpm make
them). So on Windows:

- `remove_dir_all` of a tree that holds a junction enters it and deletes the files of its target;
- `walk`, `walk_with` and `glob` enter it too, without `follow_symlinks`, and one that names an ancestor has no end but the
  length of a path;
- `compute_content_hash` hashes a tree with a link, where it has to refuse it. That is the test that showed it
  (`tests/internal/fetch.test.yo`, "a symbolic link in a tree is an error", run 52999748175, both chips).

`symlink_metadata` of a link whose target is gone is an error there, because it asks for the target first.

## Fix shape

`DT_LNK` for an entry whose reparse tag is a name surrogate; the removal of a link to a directory with `RemoveDirectory`, since
`DeleteFile` refuses one; `symlink_metadata` that does not ask for the target. The branch `v0299/windows-links` has it.
