# Two module loads in one process after `clear_module_cache()` redeclare `std/string` and fail with E0601 `ArrayList(u8)` / `ArrayList(u8)`

**Severity:** S3 — the tests' per-fixture loader (`tests/internal/verifier-*.test.yo`'s `_load_reports`) cannot load a second fixture that imports `std/sync/refcell` in one process; every other path (`yo check`, `yo verify`, `yo compile`, the LSP's per-file `mm_invalidate_document`) resets or invalidates correctly and never reaches the state. No false verdict, no wrong proof: the second load simply fails with a false "two different declarations with the same name".

Found on 2026-12-19 by lane `v91-d18` while adding the D18 boundary test to `tests/internal/verifier-list-len.test.yo` (43 of 44 tests passed; the first of two boundary fixtures loaded, the second failed). It reproduces on the base stage 1 built from `bee4c4dcbe` (develop's code): the reproducing code (`src/module-manager.yo`, `src/evaluator/module-loader.yo`) is unchanged by the lane (`git diff bee4c4dcbe -- src/module-manager.yo src/evaluator/module-loader.yo src/lsp/ src/check-watch.yo` is empty). It is pre-existing.

## Reproducer

Not minimized: the shortest failing sequence observed is the two loads below; both fixtures
are the D18 boundary fixtures in the tree.

`issues/repros/2026-12-19-two-anchored-loads-in-one-process-redeclare-std-string.yo`:

```yo
// Two `mm_load_file` loads in one process, with `clear_module_cache()` between
// them and the cached prelude env kept (the sequence `_load_reports` runs).
_load :: (fn(rel_path : &String, io : Io) -> bool)({
  std_path := resolve_std_path();
  clear_module_cache();
  mm_preload_prelude(std_path.clone(), false, io).expect("preload threw");
  outcome := mm_load_file(rel_path.clone(), std_path.clone(), false, io).expect("load threw");
  _ := _take_load_error();
  outcome.ok
});
// main loads `frame-boundary-cell-global.yo` then `frame-boundary-cell-handle.yo`
// (both import std/collections/array-list and std/sync/refcell).
```

Run from the repo root:

```text
$ yo compile issues/repros/2026-12-19-two-anchored-loads-in-one-process-redeclare-std-string.yo --std-path ./std -o r && ./r
load 1 ok=true
load 2 ok=false
```

The verbatim diagnostic of the second load (from `tests/internal/verifier-list-len.test.yo`, `-v`, 2026-12-19):

```text
fixture ./tests/spec/fixtures/valid/frame-boundary-cell-handle.yo load ok=false (expected true): error[E0601]: Cannot unify incompatible types:
Expected: "ArrayList(u8)"
Given: "ArrayList(u8)"
These are two different declarations with the same name.
    --> /home/yiyiwang/Workspace/Yo-wt/v91-d18/std/string/string.yo:305:57
    |
305 |     String(_bytes : unicode_case.to_uppercase_bytes(&src._bytes))
    |                                                         ^
...
    note: while importing this module (import chain collapsed — the error above is from the imported file)
        --> ./tests/spec/fixtures/valid/frame-boundary-cell-handle.yo:8:23
        |
      8 | { RefCell } :: import("std/sync/refcell");
        |                       ^^^^^^^^^^^^^^^^^^ (at tests/internal/verifier-list-len.test.yo:60:7)
```

## Root cause

The test helper `_load_reports` (in `tests/internal/verifier-list-len.test.yo`, `verifier-generics.test.yo`, and the other `verifier-*` internal tests) does, per fixture:

1. `clear_module_cache()` (`src/evaluator/module-loader.yo:266`): clears `g_module_cache_keys` / `_vals` / `_types`, the loading stack and the import edges — but **not** `g_cached_prelude_env`, the type-display/binding name tables, or the id-keyed registries.
2. `mm_preload_prelude(std_path, true, io)` (`src/module-manager.yo:3178`): its first line is `if(!mm_has_prelude_env(), { … load prelude … })` (`:3186`, `mm_has_prelude_env` at `:486`), so after the first fixture the prelude env is cached and every later call is a no-op.
3. `mm_load_file(rel_path, std_path, true, io)`: with the module cache cleared and the prelude env still cached, a module the first fixture pulled in (`std/collections/array-list`, `std/string/string.yo`, …) is evaluated from source again, minting fresh struct ids for `ArrayList(u8)` and `String`, while the cached prelude env and the surviving type/registry state hold the first load's ids. `std/string/string.yo:305` (`unicode_case.to_uppercase_bytes(&src._bytes)`) then unifies two `ArrayList(u8)` values whose declarations carry different ids and the unify guard (which compares ids, never names) reports `Expected: "ArrayList(u8)" / Given: "ArrayList(u8)" — two different declarations with the same name`.

Only `mm_reset()` (`src/module-manager.yo:2034`) resets both the module cache and `g_cached_prelude_env` (`:2038`, with the shared table and name tables) — the other tests in `verifier-list-len.test.yo` that need a clean prelude (the "verify-mode callee this run does not verify … with compile's shared table too (D18)" test, ~line 887) call `mm_reset()` around their load. `mm_clear_prelude_env()` (`:487`) alone is explicitly documented as not enough (`src/cli.yo:2160-2167`: "The prelude env is the biggest thing surviving `clear_module_cache()` but far from the only one — the struct-field and func registries and the id-keyed expr_info tables survive it too", and `cli.yo` keeps a `clear_module_cache()` wholesale clear only because `yo fix` does per-file invalidation instead).

The LSP cannot reach this state: `src/lsp/` never calls `clear_module_cache()` (`grep -rn clear_module_cache src/lsp/ src/check-watch.yo` is empty); `analyze_document` rides `mm_invalidate_document` (per-file, owner-tagged purge) and `_ensure_prelude` (`src/lsp/diagnostics.yo:438`) checks `mm_has_prelude_env()` before preloading — so the "cleared cache, surviving prelude env" era split does not arise there. Hence S3, not S2.

## Fix

Not fixed in this lane. The helpers' fix for the lane's own test is to call `mm_reset()` before each load (`verifier-list-len.test.yo`, the new D18 boundary test); the general fix is for `_load_reports` (or a shared helper) to `mm_reset()` between fixtures, not only `clear_module_cache()`.
