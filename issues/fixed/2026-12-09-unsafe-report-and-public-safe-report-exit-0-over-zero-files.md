# `yo unsafe-report`, `yo public-safe-report` and `yo context --list --path` report a clean zero over a path with no `.yo` file

**Severity:** S3 — the two reports print "0 sites" and "0 leaks" for a tree they never read, and the index listing prints "0 modules" for an empty path; each exits 0

**Found:** 2026-12-09, the RV-6 audit of `plans/backlog/AGENT_ONLY_POSITION.md` (stage A1), probed on the develop-built stage 1 at `c0f1d5d87` (`v86-p1p4-final`).

## Reproducer

```sh
mkdir -p tmp/rv6/empty && cd tmp/rv6
yo unsafe-report empty
yo public-safe-report empty
yo context --list --path empty
```

```text
Unsafe surface report
=====================

Scanned 0 .yo file(s); 0 declare pragma(Pragma.AllowUnsafe);.
  unsafe(...) sites: 0
    extern-call: 0
rc=0

Public stdlib safety report
===========================

Scanned 0 .yo file(s); 0 public top-level fn declaration(s) inspected.
  raw-pointer leaks: 0
rc=0

Building the context index for .../tmp/rv6/empty (key 5c54ff321b67)...
— 0 modules; yo context <module> for its items
rc=0
```

A path that does not exist is an error (`unsafe-report: path does not exist`, rc 1), so a typo is caught only when the path is also missing. `public-safe-report` is the stdlib public-boundary check (its leak count is the thing to gate on), and `yo effects ./empty` already answers the same input with `yo: error: effects: no .yo files found at empty`, rc 1.

## Root cause

The reports print the number of files they scanned and derive nothing from it.

## Fix sketch (not done in the audit lane)

`yo: error: <cmd>: no .yo files found at <path>` and rc 1 when the scan count is zero, for the three commands; the report keeps its "Scanned N file(s)" line.

**The test the fix adds:** one `tests/cli-cases/` case per command over an empty directory.

## Fixed

v0.2.87, lane rv6. `yo unsafe-report`, `yo public-safe-report` (`files_scanned == 0`) and `yo context --list` (no module in the index) now exit 1 with `<cmd>: no .yo files found at <path>` (`context`: exit 1, the no-match code). Cases: `unsafe-report-over-an-empty-directory-is-an-error`, `public-safe-report-over-an-empty-directory-is-an-error`, `context-list-over-an-empty-directory-is-an-error`.
