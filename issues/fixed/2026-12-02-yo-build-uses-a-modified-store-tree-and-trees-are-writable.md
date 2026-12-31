# `yo build` compiles a modified store tree without checking it, and store trees are writable

**Severity:** S2 — after a file inside `store/sha256/<hash>/` is edited, `yo build run --locked` compiles and runs the edited code with no diagnostic; only `yo install` re-hashes the tree. Bounded to a machine whose store was written into (the 2026-11-01 incident is the real-world case, `issues/fixed/2026-11-01-a-mutated-store-entry-is-reused-by-install-locked.md`); it extends the still-open `issues/fixed/2026-11-01-a-sweep-tool-wrote-into-the-content-addressed-store.md`, whose two recommended remedies (verify, read-only landing) have not landed (found by the 2026-12-02 build-system audit; `plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md` stage 0, item 3).

## Reproducer

The project of `issues/fixed/2026-12-02-yo-build-locked-accepts-a-lock-that-does-not-satisfy-yo-toml.md` with the pin at `v1.0.0` and `yo install` already run (`answer()` returns 1):

```sh
D=$YO_CACHE_DIR/store/sha256/ff35e7c39272bdf4d03f46886984e31717a96c06221941ae9288fdaae50e7a34   # the lock's integrity
ls -ld $D
sed -i 's/i32(1)/i32(666)/' $D/src/lib.yo         # write into the store
yo build run --locked
yo install --locked
yo build run --locked
```

## Output (yo 0.2.82, 2026-12-02)

```text
drwxr-xr-x 3 yiyiwang yiyiwang 4096 Dec  2 22:08 …/store/sha256/ff35e7c39272bdf4d03f46886984e31717a96c06221941ae9288fdaae50e7a34
$ sed -i s/i32(1)/i32(666)/ <store tree>/src/lib.yo
$ yo build run --locked
answer = 666
rc=0
$ yo install --locked
Found 1 dependency(ies) in …/app/yo.toml:
  - mylib (../mylib.git @ tag v1.0.0)
Resolving dependencies...
  mylib: the stored tree sha256-ff35e7c39272bdf4d03f46886984e31717a96c06221941ae9288fdaae50e7a34 does not hash to its name — re-fetching
yo.lock is up to date.
  mylib → v1.0.0 (1f466852e7ff)
Done.
$ yo build run --locked
answer = 1
```

The tree is `rwxr-xr-x`, writable by its owner. `yo install` detects the edit and repairs it; `yo build` does not detect it.

## Expected

`yo build` never compiles a store tree that does not hash to its name: either the tree cannot be modified in the first place (landed read-only), or the build verifies it (or reports the mismatch and refuses) before using it.

## Root cause

The 2026-11-01 fix re-hashes the stored tree inside `fetch_package` (`src/fetch.yo:898-916`), which `yo build` skips when every import root is already present in the store (`needs_fetch := _has_fetchable_unavailable(&roots)`, `src/build-runner.yo:446-451`; the roots come from `dependency_dir`, `src/manifest.yo:666-719`, which only checks that the directory exists). Trees land with ordinary permissions (the `rename` into the store, `src/fetch.yo:961`).

## Fix direction

`chmod -R a-w` on landing (Go's module cache does this); `yo cache gc` and `yo cache clean` restore write permission before deleting; verify a landed tree when a build uses it (or at least offer `yo cache verify`, which re-hashes every store tree and reports the ones that do not match their name). Tracked in `plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md`, stage 0, item 3.

## Test (to land with the fix)

A cli-case (or `tests/internal/fetch.test.yo` case) that lands a tree, edits a file in it, and runs `yo build --locked`: it must fail or restore the file instead of printing the edited answer. It fails today.

## Fix (v0.2.84, branch `v0284/buildfix`)

- **Read-only landing.** `fetch_package` makes a tree read-only (owner,
  group and other write bits cleared on every file and directory; symlinks
  skipped) right after renaming it into `store/sha256/<hash>`
  (`set_tree_writable`, `src/fetch.yo`). A tree landed by an older Yo is made
  read-only the first time it verifies. `remove_store_tree` restores write
  permission before deleting, and is what `yo cache clean`, `yo cache gc` and
  the re-fetch of a corrupted tree use; `scripts/cli-diff-test.sh` restores it
  before removing a sandbox.
- **Verified on every build.** `yo build` now runs the install resolution on
  every build (the `--locked` issue's fix), so every store tree it compiles
  against goes through `fetch_package`'s full re-hash. A tree that no longer
  hashes to its name is re-fetched by `yo install` (`repair_store`), and stops
  `yo build` with `error[E1504]: the store tree of "<name>" was modified after
  it was fetched: <dir> hashes to <actual>, and yo.lock records <expected>.
  Run `yo install` to re-fetch it.`
- **Cost, measured** (CPU time, shared box): re-hashing markdown-yo's tree
  (3.7 MB, 134 files) is about 60 ms of user+sys, against about 8.8 s for a
  no-op `yo build` of a one-file project, so a full re-hash per build is
  affordable and no cheaper stamp-based check was added.

Regression gates: `tests/cli-cases/build-store-tree-modified` (an ordinary
write into a landed tree fails; a writer that restores permission and edits
the tree makes `yo build run --locked` fail with E1504 instead of printing the
edited answer) and `tests/internal/fetch.test.yo` (a landed tree is read-only;
a mutated tree is re-fetched with `repair`). An internal test of the E1504
path tripped a double free in the aborted frame's local walk, filed as
`issues/retired/2026-12-03-an-unwound-fetch-package-frame-double-frees-a-match-binding-it-moved.md`;
the cli-case covers that path end to end.
