# A `build.doc` step fails on every module that imports `std`

**Severity:** S2 — `yo build doc` fails on any project whose sources import a `std` module, the `yo init` shape
included, while `yo doc ./src` over the same files works.

Filed 2026-12-22. Found by the v92-examples lane on a one-function library. Seen on v0.2.83, v0.2.90 and v0.2.91.

## Reproducer

`yo.toml`:

```toml
[package]
name = "r"
version = "0.0.1"
```

`build.yo`:

```yo
build :: import("std/build");
docs :: build.doc(.{ name : "docs", root : "./src", output : "yo-out/doc", title : "r" });
doc_step :: build.step("doc", "Generate documentation");
doc_step.depend_on(docs);
```

`src/lib.yo`:

```yo
{ println } :: import("std/fmt");
/// Doubles.
double :: (fn(x : i32) -> i32)(x + x);
export(double);
```

`yo build doc` on v0.2.91, rc=1, verbatim:

```
Generating documentation: docs
  Warning: lib evaluation failed, using token-only docs
doc step failed: doc: 1 of 1 module(s) failed to evaluate and would be documented from tokens only (no signatures, members untyped): lib. Pass --allow-token-only to accept token-only docs, or evaluate against the std tree these sources belong to (--std-path <dir>).
Finding .yo source files...
Found 1 file
Generating documentation...
  Documenting: lib
Skipping doc: a step it depends on failed
```

`yo doc ./src` in the same directory: rc=0.

Which modules fail, same day, same binary, one `src/lib.yo` each:

| `src/lib.yo` imports | `yo build doc` |
| --- | --- |
| nothing | rc=0 |
| a sibling file, `./other.yo` | rc=0 |
| any of `std/string`, `std/collections/array-list`, `std/assert`, `std/build`, `std/libc/stdio`, `std/fmt`, `std/fmt/index`, `std/path` | rc=1 |

## Root cause

The doc step was the only build step that evaluated modules inside the build process. `run_build`
(`src/build-runner.yo`) evaluates `build.yo`, then calls `mm_reset()` (every run without `--watch`), then
runs the steps. `mm_reset` (`src/module-manager.yo`) drops the module cache and the cached prelude, but not
the process-wide impl registries. The doc step called `run_doc` directly, which loaded the prelude a second
time: every prelude impl was registered again under fresh type identities, and from then on no `std` module
evaluated. `evaluate_build_file`'s comment already described this effect for a second build file.

The `verify`, `test` and artifact steps were never affected: each runs a child `yo`.

The loader's error was never shown: `document_one_file` (`src/doc-command.yo`) prints only "evaluation
failed, using token-only docs".

## Fix

The doc step runs a child, `yo doc <root> -o <output>` with the step's `title`, `format`, `version`, `logo`,
`favicon` and `include_private`, and the parent's `--std-path` (`_doc_step_argv`, `src/build-runner.yo`), as
the `verify` and `test` steps do.

`mm_reset` itself is unchanged; see `issues/2026-12-22-a-load-after-mm-reset-registers-the-prelude-impls-twice.md`.

## Test

`tests/cli-cases/build-doc-step-over-a-module-that-imports-std`.
