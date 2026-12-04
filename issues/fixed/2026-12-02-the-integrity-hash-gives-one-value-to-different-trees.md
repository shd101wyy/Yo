# The integrity hash in `yo.lock` gives one value to different trees

**Severity:** S2 — three independent ways make two different dependency trees hash alike; because the store is keyed by that hash, the second package to land is silently served the first one's bytes, and `yo.lock` cannot detect a swapped tree. Tolerable while the only source is the origin git remote over TLS; it must be fixed before any mirror is trusted on the strength of the hash (found by the 2026-12-02 build-system audit; `plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md` stage 1).

## Reproducer

Six local git repositories, each with one commit tagged `v1.0.0` (no `yo.toml` inside), and a project that depends on all of them:

| Package | Files (exact bytes) | Difference from its partner |
| --- | --- | --- |
| `one` | `a` = `Xfile:b\nY` (`58 66 69 6c 65 3a 62 0a 59`) | one file whose content imitates the next file's header |
| `two` | `a` = `X`, `b` = `Y` | two files |
| `lf` | `blob.bin` = `A\nB` (`41 0a 42`) | LF |
| `crlf` | `blob.bin` = `A\r\nB` (`41 0d 0a 42`) | CR-LF: different bytes in a non-text file |
| `hid1` | `k` = `k`, `.h/x` = `one` | content under a dot-directory |
| `hid2` | `k` = `k`, `.h/x` = `two` | content under a dot-directory |

```toml
[package]
name = "probe"
version = "0.1.0"

[dependencies]
two = { git = "../two", tag = "v1.0.0" }
one = { git = "../one", tag = "v1.0.0" }
crlf = { git = "../crlf", tag = "v1.0.0" }
lf = { git = "../lf", tag = "v1.0.0" }
hid1 = { git = "../hid1", tag = "v1.0.0" }
hid2 = { git = "../hid2", tag = "v1.0.0" }
```

```sh
yo install
grep -e name -e integrity yo.lock
ls $YO_CACHE_DIR/store/sha256/
```

## Output (yo 0.2.82, 2026-12-02; `YO_CACHE_DIR` and `HOME` private to the run)

```text
Resolving dependencies...
Wrote yo.lock (6 package(s)).
  two → v1.0.0 (14ea374bccc2)
  one → v1.0.0 (d3c07f89f0a7)
  crlf → v1.0.0 (065778b8e6a4)
  lf → v1.0.0 (29b12dbe6cf3)
  hid1 → v1.0.0 (a9d01821bedc)
  hid2 → v1.0.0 (0179e9c6d921)
Done.
name = "crlf"
integrity = "sha256-b9e33a9f4f4131bdaf41703f2b4c57ca14d5d080e8a534c5b89d6c27f4c8032a"
name = "hid1"
integrity = "sha256-3deaa12afb90974aad24b37724a72f4d68f047168c51231f81e0547c51bf836a"
name = "hid2"
integrity = "sha256-3deaa12afb90974aad24b37724a72f4d68f047168c51231f81e0547c51bf836a"
name = "lf"
integrity = "sha256-b9e33a9f4f4131bdaf41703f2b4c57ca14d5d080e8a534c5b89d6c27f4c8032a"
name = "one"
integrity = "sha256-72094c9a8951df4ae192162e0716d07233926e200b9ed5afcd8a3cdc5d2ebe7c"
name = "two"
integrity = "sha256-72094c9a8951df4ae192162e0716d07233926e200b9ed5afcd8a3cdc5d2ebe7c"
$ ls $YO_CACHE_DIR/store/sha256/
3deaa12afb90974aad24b37724a72f4d68f047168c51231f81e0547c51bf836a
3deaa12afb90974aad24b37724a72f4d68f047168c51231f81e0547c51bf836a.verified
72094c9a8951df4ae192162e0716d07233926e200b9ed5afcd8a3cdc5d2ebe7c
72094c9a8951df4ae192162e0716d07233926e200b9ed5afcd8a3cdc5d2ebe7c.verified
b9e33a9f4f4131bdaf41703f2b4c57ca14d5d080e8a534c5b89d6c27f4c8032a
b9e33a9f4f4131bdaf41703f2b4c57ca14d5d080e8a534c5b89d6c27f4c8032a.verified
```

Six packages, three store directories. The tree that landed first is what every later package with the same hash is served: `blob.bin` in `b9e33a9f…` holds `41 0d 0a 42` (the CR-LF bytes), so `lf` is given `crlf`'s content, and `.h/x` in `3deaa12a…` holds `one`, so `hid2` is given `hid1`'s.

## Expected

Six distinct hashes, six store directories, each tree byte-for-byte the package's own.

## Root cause

All in `compute_content_hash` (`src/fetch.yo:186-319`):

1. **No length framing.** The stream is `file:<path>\n` followed by the raw content (`:291-303`), so content can imitate a header: `a` = `Xfile:b\nY` and the pair `a` = `X`, `b` = `Y` produce the same byte stream.
2. **CR-LF folding of every file.** Each file goes through `normalize_line_endings` (`:112`, called at `:302`) whether or not it is text, so a binary file's bytes can differ and still hash alike.
3. **Dot-directories are skipped** (`is_hidden`, `:241-246`) although they are extracted into the store, so their contents are unhashed and unverified.
4. Mode bits (the executable bit) are not hashed either (read; not separately reproduced).

## Fix direction

A new versioned hash (`yo1-sha256-…`) built the way Go's `h1:` is: one line per file, `<sha256 of the content>  <path>\n`, sorted, then hashed; over every file including dot-directories; with the executable bit; without CR-LF folding. Identical bytes on Windows come from extracting with `-c core.autocrlf=false`, not from normalizing in the hash. `yo.lock` v3 records it; v2 hashes are recomputed on the next install. `docs/en-US/BUILD_SYSTEM.md` and `docs/zh-CN/BUILD_SYSTEM.md` ("Cross-platform stability: the hash normalizes `\r\n` → `\n`") change with it. Tracked in `plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md`, stage 1, item 1.

## Test (to land with the fix)

A `tests/internal/fetch.test.yo` case hashing the three pairs above (as directories built in `temp_dir()`) and asserting each pair differs. It fails today (each pair is equal).

## Fix (v0.2.85, PACKAGE_SOURCES_AND_MIRRORS stage 1 item 1)

`compute_content_hash` (`src/fetch.yo`) is now the yo1 hash: one line `<hex sha256 of the bytes>  <path>\n` per file, sorted by path, hashed again into `yo1-sha256-<hex>`; every file counts, dot-directories included; no CR-LF folding (`_extract_tree` checks out with `-c core.autocrlf=false -c core.eol=lf`); a path holding a newline is an error. It also returns the hashed `size`. `yo.lock` is format 3 (`integrity = "yo1-sha256-…"`, `size = …`).

Mode bits are NOT hashed, unlike the fix direction above (Fable ruling 2026-12-04, adopted): the filesystem cannot report git's executable bit on Windows (the CRT synthesises it from the extension), and builds re-hash the store from the filesystem, so a hash carrying the bit would give a Windows host another value for the same tree (markdown-yo's tree has eleven executable scripts). Instead a store tree carries no mode bits either: `set_tree_writable` lands every file `0444` and every directory `0555`, so two commits that differ only in a `chmod +x` share one store directory and neither decides what the other is served. A dependency's script runs through its interpreter.

A fourth way, found while fixing (read, not reproduced on 0.2.82): the old hash read a symbolic link's target bytes, so a link and a plain file could hash alike, and a real link in a store tree lets a module read leave the hashed tree. `_extract_tree` now checks out with `-c core.symlinks=false` (a link becomes a plain file holding its target, as on a host without symlinks), and a link found in a tree is a hash error.

A format 2 lock is still read: its `sha256-…` trees are verified with the old hash (`compute_v2_content_hash`), `yo install` rewrites the lock as format 3, and `yo build` and `--locked` leave it alone. That reading stays only while the seed writes format 2, since CI runs the seed's `yo install --locked` on the repository's own `yo.lock`.

Tests: `tests/internal/fetch.test.yo` (the three pairs hash apart; the line format against an independently computed value; a symlink in a tree is an error; a landed tree is exactly `0444`/`0555`), `tests/package-tree-hash.test.yo` (a pinned yo1 value for a tree with a `100755` script, run by every native leg), `tests/cli-cases/install-tree-hash-distinct` (the six packages above land in six store directories, and two remotes differing only in an executable bit share a seventh with no executable file in the store; the v0.2.83 seed prints `store trees: 3` for the six).
