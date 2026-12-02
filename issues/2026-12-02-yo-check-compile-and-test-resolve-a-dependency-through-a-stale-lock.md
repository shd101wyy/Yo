# `yo check`, `yo compile` and `yo test` resolve a dependency through a lock that no longer satisfies `yo.toml`

**Severity:** S3 — the commands that never resolve (they only read the lock) compile and run the OLD tree after a pin in `yo.toml` moved, with no hint that `yo.lock` is stale. Bounded: `yo build` and `yo install` now re-resolve (or fail under `--locked`), and the tree used is the one the lock names. The residue of `issues/fixed/2026-12-02-yo-build-locked-accepts-a-lock-that-does-not-satisfy-yo-toml.md`, whose fix covered `yo build` only (`plans/backlog/PACKAGE_SOURCES_AND_MIRRORS.md` stage 0, item 2).

## Reproducer

The fixture of `tests/cli-cases/build-locked-stale-pin` (a local bare repository `remote.git` with tags `v1.2.0` and `v2.0.0`, whose `version()` returns the tag; the project pins `tag = "v1.2.0"` and prints `remote ${remote.version()}`):

```sh
yo install
sed 's/v1\.2\.0/v2.0.0/' yo.toml > t && mv t yo.toml   # move the pin; leave yo.lock alone
yo compile src/main.yo -o app && ./app
yo build run
```

## Output (tree binary of `v0284/buildfix`, 2026-12-03; clang header chatter elided)

```text
$ yo compile src/main.yo -o app && ./app
remote 1.2.0
$ yo build run
Wrote yo.lock (1 package(s)).
remote 2.0.0
```

## Expected

`yo compile` (and `yo check`, `yo test`) either use the tree `yo.toml` asks for or say why they cannot: "yo.lock does not satisfy yo.toml for `remote`: run `yo install`".

## Root cause

`resolve_import_roots` maps a git dependency through `dependency_dir` (`src/manifest.yo`), which finds the lock entry by NAME and checks only that its store tree exists; it never compares the entry's ref with the manifest's requirement. `yo build` no longer relies on it alone (it runs the resolver first); the other commands still do.

## Fix direction

In `dependency_dir`, compare the lock entry against the dependency's requirement with the resolver's own predicate (`locked_entry_satisfies`, `src/resolver.yo`, network-free) and report the dependency as unavailable with the reason above when it fails. `manifest.yo` cannot import `resolver.yo` (the resolver imports the manifest), so the predicate moves to a module both can import (for example `src/lock-file.yo`, beside `LockEntry`).

## Test (to land with the fix)

A cli-case that installs, moves the pin, then runs `yo check src/main.yo` (or `yo compile`): it must fail naming `remote` and `yo install`. It succeeds today with the old tree.
