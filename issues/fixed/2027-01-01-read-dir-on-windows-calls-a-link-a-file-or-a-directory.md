# `read_dir` on Windows calls a link a file or a directory, so `remove_dir_all` empties what a junction names

**Severity:** S1 (data loss: files outside the tree are deleted; read from the code on 2027-01-01)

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

## Repair

- An entry whose reparse tag is a name surrogate (a symbolic link or a junction) is `DT_LNK`. Other reparse points, such as a file
  that a cloud drive has not fetched, stay what they look like.
- The removal of a link to a directory is `RemoveDirectory`: `DeleteFile` refuses one, and what the link names stays.
- `symlink_metadata` answers for the link itself, so a link that names nothing has an answer.

`yo build` also looks for its own links in `yo-out/deps` with `read_dir`, and never found one on Windows.

Tests: `tests/fs/fs-convenience.test.yo`, with junctions, and with symbolic links where Windows lets the user make them. They pass on
Windows x64 and arm64, through C and through LLVM (run 53028760631), and so does the test of `compute_content_hash` above.
