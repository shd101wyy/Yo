# `yo doc` and the `build.doc` step exit 0 when they find no `.yo` file

**Severity:** S3 — a docs step over a mistyped or emptied root reports success and writes no page

**Found:** 2026-12-09, the RV-6 audit of `plans/backlog/AGENT_ONLY_POSITION.md` (stage A1), probed on the develop-built stage 1 at `c0f1d5d87` (`v86-p1p4-final`).

## Reproducer

```sh
mkdir -p tmp/rv6/empty && cd tmp/rv6
yo doc empty -o /tmp/rv6doc-empty
```

```text
Finding .yo source files...
No .yo files found to document.
rc=0
```

The same through the build system, with `build.yo`:

```yo
build :: import("std/build");
d :: build.doc(.{ name : "docs", root : "./emptytests" });
s :: build.step("doc", "docs of nothing");
s.depend_on(d);
```

```text
$ yo build doc
Generating documentation: docs
Finding .yo source files...
No .yo files found to document.
rc=0
```

`yo doc plain.yo` over a module with no documented item prints `Documentation generated successfully!` and exits 0 too; that one is a report of an empty module, and is left as it is.

`yo check`, `yo fix`, `yo effects` and `yo verify` over the same empty directory exit 1 (`no .yo files found at empty`).

## Root cause

`yo doc` treats "no source file" as a message, not an error, and the build runner's `doc` step takes the subcommand's exit code.

## Fix sketch (not done in the audit lane)

`yo: error: doc: no .yo files found at <path>`, rc 1, in both `yo doc` and the `build.doc` step; the success line prints the page count (`Documentation generated successfully: N module page(s)`).

**The test the fix adds:** `tests/cli-cases/doc-an-empty-directory-is-an-error` and `build-doc-step-over-an-empty-root`.

## Fixed

v0.2.87, lane rv6. `run_doc` (src/doc-command.yo) returns `doc: no .yo files found at <path>`; the `build.doc` step reports it as a failed step. The success line already printed the module and item counts. Cases: `doc-an-empty-directory-is-an-error`, `build-doc-step-over-an-empty-root-is-an-error`.
