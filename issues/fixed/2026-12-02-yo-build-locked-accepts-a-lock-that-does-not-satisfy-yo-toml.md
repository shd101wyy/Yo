# `yo build` — with or without `--locked` — ignores a `yo.toml` that no longer matches `yo.lock`

**Severity:** S2 — `yo build --locked` exits 0 and builds the OLD dependency tree after a pin in `yo.toml` was edited without regenerating `yo.lock`, so a CI job that gates on `--locked` does not catch an edited manifest with an unedited lock. Bounded: the tree built is the one the lock names (deterministic), and `yo install --locked` run first reports the mismatch (found by the 2026-12-02 build-system audit; `plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md` stage 0, item 2).

## Reproducer

A local bare repository `mylib.git` with tags `v1.0.0` (`answer()` returns 1) and `v2.0.0` (returns 2), and a project depending on it:

```toml
[package]
name = "app"
version = "0.1.0"

[dependencies]
mylib = { git = "../mylib.git", tag = "v1.0.0" }
```

```yo
build :: import("std/build");

exe :: build.executable(.{ name : "app", root : "./src/main.yo" });
run_step :: build.step("run", "Run the application");
run_step.depend_on(build.run(exe));
```

```yo
{ println } :: import("std/fmt");
{ answer } :: import("mylib");

main :: (fn() -> unit)({
  println(`answer = ${answer()}`);
});

export(main);
```

```sh
yo install && yo build run        # answer = 1
sed -i 's/v1.0.0/v2.0.0/' yo.toml   # edit the pin; leave yo.lock alone
yo build run --locked             # rc 0, prints: answer = 1
yo build run                      # rc 0, prints: answer = 1 (the lock is not refreshed either)
yo install --locked               # the command that does check
```

## Output (yo 0.2.82, 2026-12-02)

```text
$ yo build run --locked           # rc 0
  (cached: inputs unchanged, skipping compile)
answer = 1
$ yo build run                    # rc 0
answer = 1
$ yo install --locked
error[E1503]: --locked: yo.lock is out of date:
  ~ mylib: git+../mylib.git#v1.0.0 @ 1f466852e7ffb6566f5b359964ae6ab11a9a426d → git+../mylib.git#v2.0.0 @ 2cce49730850119384f81984cba6909594364d54
Run 'yo install' without --locked to update it.
help: run `yo explain E1503` for more information
```

`yo.lock` is unchanged after all three commands.

## Expected

`yo build run --locked` fails with the E1503 diagnostic `yo install --locked` gives. Without `--locked`, `yo build` re-resolves the changed pin (as `plans/archive/BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md` §4.3 promised: "if the manifest changed it is re-resolved … with `--locked` an out-of-date lock is an error") and builds `v2.0.0`.

## Root cause

`yo build` runs the resolver only when some import root is missing from the store (`needs_fetch := _has_fetchable_unavailable(&roots)`, `src/build-runner.yo:446-451`), and a dependency's directory is looked up in the lock by NAME alone (`dependency_dir`, `src/manifest.yo:666-719`): any entry named `mylib` with an integrity hash whose tree is in the store satisfies it, whatever ref `yo.toml` now asks for. `yo check`, `yo compile` and `yo test` share that lookup, so they use the old tree too.

## Fix direction

The pure check already exists: `locked_entry_satisfies` (`src/resolver.yo:868`) needs no network. Run it over the direct dependencies wherever import roots are resolved. On a mismatch `yo build` re-resolves (an error under `--locked`) and the other commands report "yo.lock does not satisfy yo.toml for `<name>` — run `yo install`".

## Test (to land with the fix)

A cli-case that installs a path-or-local-git dependency, edits the pin, then runs `yo build --locked` and expects rc 1 with E1503. It fails today (rc 0).

## Fix (v0.2.84, branch `v0284/buildfix`)

`yo build` now runs the install resolution itself (`resolve_and_fetch`, the
code `yo install` runs) on every build of a project that declares a dependency
or has a `yo.lock`, instead of only when a store tree is missing
(`resolve_build_import_roots`, `src/build-runner.yo`). The resolver reuses
every lock entry that still satisfies its requirements without the network, so
an unchanged project pays only the store-tree re-hash; a changed pin is
re-resolved and `yo.lock` rewritten, and under `--locked` the build fails with
the same E1503 diff `yo install --locked` prints. The resolver gained a
`quiet` option (no "yo.lock is up to date." on every build) and a
`repair_store` option (see the store issue). The now-unused
`UnavailableImport.fetchable` field is gone.

Regression gates: `tests/cli-cases/build-locked-stale-pin` (install, build,
move the pin, `build run --locked` → rc 1, E1503 with the diff, `yo.lock`
unchanged) and `tests/cli-cases/build-reresolves-changed-pin` (the same
without `--locked` → `yo.lock` rewritten at v2.0.0, `remote 2.0.0` printed).

Not in this fix: `yo check`, `yo compile` and `yo test` still map a dependency
through the lock by name alone (they never resolve), filed as
`issues/2026-12-02-yo-check-compile-and-test-resolve-a-dependency-through-a-stale-lock.md`.
