# The stamp of an in-process watch round misses the modules behind a cached one

**Severity:** S1 — after the second or third edit `yo build --watch` leaves the old program in place and reports success, and a plain `yo build` after it does the same. In no release: `build --watch` built nothing from v0.2.80 to v0.2.95, and since v0.2.96 each round is a process of its own.

Found 2026-12-29 with the compiler of v0.2.96's batch 14. Held back the in-process rounds
(`plans/backlog/COMPILE_TIME.md` §5.7).

## Reproducer

`main.yo` imports `words.yo` and `area.yo`; `area.yo` imports `shape.yo`.

1. `yo build --watch`. `yo-out/<target>/bin/app.deps` names all four files.
2. Edit `words.yo`. The round is right; `app.deps` now names `main.yo` and `words.yo` only.
3. Edit `shape.yo`. The round prints `(cached: inputs unchanged, skipping compile)`; the program is the old one.
4. End the watch, run `yo build`: still the old program.

## Root cause

`module_cache_hit` (`src/input-record.yo`) replays what a cached module's load read, so that a round's record is a
clean build's. `demand_load_module` (`src/module-manager.yo`) answers a cached module before it reaches
`_load_module_at_abs`, which holds the call. So no import replays anything.

## Fix

In v0.2.98, with the rounds that start from evaluated std (`src/build-copies.yo`):

- `demand_load_module` calls `module_cache_hit` for a cached module and `module_cycle_hit` for one that is still being
  loaded. `module_load_end` marks its module as replayed, so in a process that compiles once nothing is walked twice.
- The prelude's load is recorded, and `mm_preload_prelude` replays it when the prelude is there already.
- `scripts/bootstrap/rebuild_gate.py` compares `app.deps` with the clean build's.
