# `yo build` compiles a modified store tree without checking it, and store trees are writable

**Severity:** S2 — after a file inside `store/sha256/<hash>/` is edited, `yo build run --locked` compiles and runs the edited code with no diagnostic; only `yo install` re-hashes the tree. Bounded to a machine whose store was written into (the 2026-11-01 incident is the real-world case, `issues/fixed/2026-11-01-a-mutated-store-entry-is-reused-by-install-locked.md`); it extends the still-open `issues/2026-11-01-a-sweep-tool-wrote-into-the-content-addressed-store.md`, whose two recommended remedies (verify, read-only landing) have not landed (found by the 2026-12-02 build-system audit; `plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md` stage 0, item 3).

## Reproducer

The project of `issues/2026-12-02-yo-build-locked-accepts-a-lock-that-does-not-satisfy-yo-toml.md` with the pin at `v1.0.0` and `yo install` already run (`answer()` returns 1):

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
