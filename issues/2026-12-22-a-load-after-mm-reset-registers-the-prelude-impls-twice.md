# After `mm_reset`, loading the prelude again breaks every `std` import: `yo context --deps` with a std copy

**Severity:** S3 — `yo context --deps` indexes no module of a dependency that is a `std` tree of its own: every
one is `(untyped)`, with no types in any answer.

Filed 2026-12-22, from the root cause of
`issues/fixed/2026-12-22-a-build-doc-step-fails-on-a-module-that-imports-std.md`. Open: the `build.doc` step no
longer reaches it, `yo context` still does.

## Reproducer

A project whose path dependency is a copy of a release's `std`:

```bash
cp -r <release>/lib/yo/v0.2.91/std fork
printf '[package]\nname = "fork"\nversion = "0.0.1"\n' > fork/yo.toml
mkdir app
printf '[package]\nname = "app"\nversion = "0.0.1"\n\n[dependencies]\nfork = { path = "../fork" }\n' > app/yo.toml
cd app && yo install && yo context --deps --list
```

`yo` 0.2.91, rc=0, the end of the output, verbatim:

```
— 378 modules; yo context <module> for its items
Note: 189 module(s) are marked (untyped) — the evaluator could not load them.
```

The 189 modules of the first corpus, the bundled `std`, load. All 189 of `fork` print, for example:

```
  Warning: assert evaluation failed, using token-only docs
```

The control, the same directory as the only corpus (`yo context --path ../fork --list`, with its own
`YO_CONTEXT_CACHE` so that the index is built again): `189 modules` and no `(untyped)` mark.

## Root cause

`mm_reset` (`src/module-manager.yo`) says the next load starts from a clean evaluator universe. It drops the
module cache, the cached prelude env, the shared `ExprInfoTable` and the loader context, and not the
process-wide impl registries. The next load of a prelude registers every prelude impl a second time under
fresh type identities, and `std` modules evaluated after that fail.

`yo context` calls it from `_enter_std_root` (`src/doc/context-index.yo`) when a corpus names another `std`
root than the one before it, which is this case: `--deps` indexes several corpora in one process.

The loader's error is not shown: `document_one_file` (`src/doc-command.yo`) prints only "evaluation failed".

## Direction

Either `mm_reset` empties the registries too, or a second evaluator universe runs in a child process, as the
build's `verify`, `test`, artifact and doc steps do. `yo compile` also calls `mm_reset` after codegen, to free
memory, and loads nothing afterwards.
