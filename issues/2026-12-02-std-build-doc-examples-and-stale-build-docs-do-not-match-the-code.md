# The `std/build.yo` doc examples fail with E0007 when copied, and two build texts describe code that is gone

**Severity:** S3 — documentation and template defects: the first example in `std/build.yo`'s module doc (and four more) use the removed `{ name : … }` record form and fail when pasted into a `build.yo`; `docs/*/BUILD_SYSTEM.md` says a `.verified` store tree is reused without hashing, which the code stopped doing on 2026-11-01; `yo init` writes an unused import into `build.yo` (found by the 2026-12-02 build-system audit).

## Reproducer

The example at the top of `std/build.yo`, copied into a `build.yo` next to a `yo.toml` and a `src/main.yo`:

```yo ignore
build :: import("std/build");

mod :: build.module({ name : "default" }); // a [modules] entry of yo.toml
exe :: build.executable({ name : "my-app", root : "./src/main.yo" });
install :: build.step("install", "Build all artifacts");
install.depend_on(exe);
```

```sh
yo build --list-steps
```

## Output (yo 0.2.82, 2026-12-02)

```text
error[E0007]: `{ ... }` is a block, and a block separates statements with `;`. A record literal is written `.{ a, b }`
  --> build.yo:3:21
  |
3 | mod :: build.module({ name : "default" }); // a [modules] entry of yo.toml
  |                     ^
help: run `yo explain E0007` for more information
yo: error: Error: Failed to evaluate build file build.yo
```

With `.{ name : … }` the same file evaluates (`Available steps: install (default)	Build all artifacts`).

## The three defects

1. **Doc examples in `std/build.yo`**: the `{ name : … }` form (a block since the brace-groups change, `plans/reference/BRACE_BLOCKS.md`) at `std/build.yo:11-12`, `:414-418` (`build.option`), `:472-474` (`build.manifest()`), `:524-534` (`build.doc`) and `:602` (`build.verify`).
2. **Stale `.verified` paragraph**: `docs/en-US/BUILD_SYSTEM.md:1238` (and the same paragraph in `docs/zh-CN/BUILD_SYSTEM.md`) says "a stored tree with its `.verified` marker is used as is (no network, no hashing)". `fetch_package` re-hashes every stored tree on every reuse (`src/fetch.yo:898-908`, the 2026-11-01 fix); the marker is informational. (`yo build` is the exception, `issues/fixed/2026-12-02-yo-build-uses-a-modified-store-tree-and-trees-are-writable.md`.)
3. **Unused import in the `yo init` template**: `generate_build_yo` (`src/init.yo:80`) emits `{ assert, panic } :: import("std/assert");` into every new `build.yo`, where nothing uses it (`yo init` in an empty directory writes it as line 2 of `build.yo`; the redesign recorded it as B14).

## Fix direction

Rewrite the examples with `.{ … }` (and `yo fmt` them), correct the paragraph in both languages, and drop the import from the template (with the `yo init` cli-case goldens).

## Test (to land with the fix)

For the examples: the doc-example check (`scripts/check-embedded-yo.sh`, or a `yo doc` pass) over `std/build.yo`'s comments. For the template: the `yo init` cli-case golden loses the import line.
