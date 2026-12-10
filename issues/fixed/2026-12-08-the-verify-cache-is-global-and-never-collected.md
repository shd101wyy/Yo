# The verify cache is global and never collected

**Severity:** S3: unbounded disk growth that no command reclaims. No wrong verdict.

**Status: FIXED 2026-12-09 (v0.2.87, VCACHE-1).** Filed 2026-12-08 from `plans/backlog/DEFAULT_ON_VERIFICATION.md` §5 item 10, which judged it an S-sized item for S4 and left it unfiled. The fix moves the cache into the project (maintainer, 2026-12-08). **Measured on:** the coordinator box, 2026-12-08, `origin/develop` `bfadf49ba`.

## Symptom

Every proof obligation ever solved, from any project, lands as one JSON file in `~/.cache/yo/verify-cache/` (`verify_cache_dir` and `_cache_store`, `src/verifier/driver.yo`). On the measuring box that is 33,671 files and 136 MB, the oldest from 2026-09-27. §5 item 10 measured 22,206 files and 90 MB on 2026-11-15.

```
$ ls ~/.cache/yo/verify-cache | wc -l
33671
$ du -sh ~/.cache/yo/verify-cache
136M
```

Nothing removes it:
- `yo cache clean` removes only the dependency store (`_cache_clean`, `src/main.yo`).
- `yo cache gc` sweeps only the store and `context/` (`_cache_gc`).
- `verify-cache` appears only in `src/verifier/`.

A user who wants to re-prove one project from scratch can pass `--no-cache` on every run. They can also delete the global directory, but that discards every other project's verdicts as well.

## Root cause

1. **Wrong owner.** The verdicts belong to one project's sources, but they live in a per-user directory shared by all projects. So no project-scoped command can find or remove them. Since D10, `yo build` proves every module of its own package and a consumer never proves a dependency, so almost no verdict is shared between two projects. Sharing is what a global cache would buy, and it barely happens.
2. **No liveness.** The key is a sha256 over the epoch, the solver's `--version`, the budget and the canonical query (`_cache_key_of`). A bump of `VERIFIER_CACHE_EPOCH`, a new Z3, or an edit to a contract strands the old entries, and nothing in the file name says which. A hit only reads the file (`_cache_lookup`), so mtime does not tell a used entry from a dead one.

Once verification is on by default (S6a), every user's cache grows this way.

## Recommendation

1. **The cache lives in the project.** It goes in `<project>/yo-out/verify-cache/`, where the project is the directory of the nearest `yo.toml` above the verified file: the same root `import("dep")` resolves through, and the same `yo-out/` that `yo init`'s `.gitignore` already ignores.
   - Deleting `yo-out/` clears the project's verdicts and nothing else.
   - A file outside any project (a scratch `tmp/fixme.yo`) keeps the global `<cache>/verify-cache/`.
   - `YO_VERIFY_CACHE_DIR` overrides both. That lets CI, or many worktrees of one repo, share one directory on purpose.
2. **Entries are stored under the epoch:** `verify-cache/e<EPOCH>/<key>.json`. An epoch bump then strands a directory, not loose files, and a sweep drops it wholesale.
3. **A hit touches the entry** (`_cache_lookup` updates its mtime), so mtime means "last used".
4. **`yo cache gc`** sweeps the global fallback directory: every non-current epoch, plus current-epoch entries unused for 30 days. It also deletes the legacy flat `~/.cache/yo/verify-cache/*.json` from before this change. **`yo cache clean`** removes the global `verify-cache/` too. A verdict is always recomputable, so neither loses anything.
5. Update the docs in both languages: FORMAL_VERIFICATION's cache paragraph and BUILD_SYSTEM's `yo-out/` layout.

A cost to state, not a blocker: two worktrees of one repo no longer share verdicts unless `YO_VERIFY_CACHE_DIR` points them at one directory.

## Test

- **cli-case (sandboxed `HOME`):** a project with one proved function, run `yo verify` twice. The second run reports `cached: proved`, `yo-out/verify-cache/e<EPOCH>/` holds the entry, and `~/.cache/yo/verify-cache` does not exist. Deleting `yo-out/` makes the next run solve again.
- **cli-case:** a file outside any project still uses the global directory. Seed it with an old-epoch directory, a legacy flat entry, and current-epoch entries with old and fresh mtimes; `yo cache gc` keeps only the fresh current-epoch entry.
- **`tests/internal/verifier.test.yo`:** a hit advances the entry's mtime.

All three fail before the fix: today the entry lands in the global directory, `gc` does not look at `verify-cache`, and `_cache_lookup` only reads.

## Fix (2026-12-09)

Landed as the recommendation says, with these decisions where it left a choice open:

- **One root per run, not per file.** The solver pool answers many functions at once, so a run's `VerifyRunConfig.cache_root` is the root of its entry file (`yo check`/`yo compile`: the file; `yo verify`: the first collected file), not one root per function. A `yo verify` over directories of two projects therefore writes all its verdicts to the first one's `yo-out/`. Verdicts stay valid wherever they sit, so the cost is only a cold miss.
- **`YO_VERIFY_CACHE_DIR` is the `verify-cache` root**, not an epoch directory: entries land in `<it>/e<EPOCH>/`, so the same sweep serves the override. `yo cache gc` sweeps it as well as the global root (CI prunes the shared directory this way); `yo cache clean` removes the global root only, because the override names a directory the user chose on purpose.
- **Touch-on-hit is a rewrite of the entry with its own text** (`_cache_lookup`), not `utime(2)`: the driver's file shims are the portable set (a 1-arg Windows `mkdir` already forced `system(3)` there), and an entry another process reads mid-rewrite is corrupt, which is a miss.
- **`yo cache gc` prints one `Verify cache <root>: ...` line per existing root**, and nothing for a root that does not exist, so the existing `cache-gc` goldens are unchanged.
- The global root now comes from `get_global_cache_dir` (the driver had a second copy of the resolution order, without the Windows default).

Tests: `tests/cli-cases/verify-cache-lands-in-the-project-yo-out`, `verify-cache-dir-override`, `verify-cache-outside-a-project-is-global` and `cache-gc-verify-cache` (a stand-in solver script that answers `unsat` and logs each query, so no Z3 is needed and the solver calls are counted), and two hermetic tests at the end of `tests/internal/verifier.test.yo`.
