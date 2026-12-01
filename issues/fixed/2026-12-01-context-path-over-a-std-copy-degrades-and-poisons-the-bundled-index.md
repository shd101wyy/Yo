# `yo context --path <a std copy>` degrades every module and the degraded index then answers bundled-std queries

**Severity:** S3 — after one `yo context --path ./std` in a worktree whose `std/` matches the binary's bundled
std, plain `yo context` queries print `(untyped)` token-only entries for 136 of 172 modules until someone passes
`--refresh`

Filed 2026-12-01 by lane gen0 (v0.2.83), found while writing GENERATORS.md §12's census script, which reads
signatures from the index.

## Reproducer

With the v0.2.82 candidate binary `$S1` (`yo 0.2.81` + the v0.2.82 batch, bundled std at `<tree>/std`) and a
worktree whose `std/` has the same content (both key `5dc485151a53`), each step in its own cache:

```sh
export YO_CONTEXT_CACHE=$(mktemp -d)
$S1 context --refresh --list --format json | jq '[.modules[] | select(.degraded)] | length'   # 0
$S1 context --refresh --path ./std --list --format json | jq '[.modules[] | select(.degraded)] | length'  # 136
$S1 context --list --format json | jq '[.modules[] | select(.degraded)] | length'            # 136: the bundled query reuses it
```

The second step prints, for 136 modules:

```text
Building the context index for /home/…/v83-gen0/std (key 5dc485151a53)...
  Warning: allocator evaluation failed, using token-only docs
  Warning: assert evaluation failed, using token-only docs
  Warning: async/channel evaluation failed, using token-only docs
```

The same happens from `/tmp` with an absolute `--path`. `yo check <tree>/std/assert.yo` on the same file is fine:
it prints "every entry lives inside the std tree at …/std; using it as the std root for this run".

## Root cause

Two faults, in `src/doc/context-index.yo`:

1. `context_index_ensure` evaluates every file of the corpus against `resolve_std_path()`, the binary's bundled
   std, even when the corpus is itself a std tree. A module of the copy (`<tree>/std/assert.yo`) then loads beside
   the bundled prelude and the bundled std modules it imports, and `document_one_file`'s `mm_load_file` fails, so
   the module falls back to `build_doc_module_from_tokens` (`degraded : true`). `yo check` avoids this by switching
   the std root when every entry lies inside a std tree; the indexer has no such rule.
2. `context_tree_key` hashes the corpus name (`std`, the root's last segment, for both), the index format, the
   building compiler's version and the files' contents. The std the corpus was evaluated against is not part of the
   key, so the degraded index of the copy and the full index of the bundled std share one key. Whichever is built
   first is served to both.

## Fix

Fixed in v0.2.83 (branch `v0283/context-std-path-key`).

- `corpus_std_root` (`src/module-manager.yo`) picks the std a corpus is evaluated against: an explicit `--std-path` or
  non-empty `YO_STD` wins, as in `yo check`; otherwise the nearest ancestor of the corpus root that holds a
  `prelude.yo` (a std copy evaluates itself); otherwise `resolve_std_path()`. `context_index_ensure` and the barrel
  origin sweep use it, and `mm_reset()` runs when two corpora of one run name different stds.
- `context_tree_key` gains a `std <identity>` line: `self` when the corpus is its own std root, else a hash of the
  evaluating std's content. A std copy and the bundled std of equal content share one (correct, fully typed) index;
  evaluations that can differ never share a key. Existing caches re-key and rebuild once.
- Tests: cli-case `context-path-over-a-std-tree-evaluates-it-against-itself` (fails on the v0.2.82 binary with
  `uses_helper` untyped) and the last test of `tests/internal/context-index.test.yo` (key moves with the std).
- Repro after the fix: 172 modules, 0 degraded for all three steps.

## Workaround

`yo context --refresh` rebuilds the shared entry. The entry this lane poisoned in `~/.cache/yo/context/` was rebuilt
the same day.
