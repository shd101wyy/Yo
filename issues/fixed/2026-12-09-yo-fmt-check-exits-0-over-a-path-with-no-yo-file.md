# `yo fmt --check` exits 0, silently, over a path that holds no `.yo` file

**Severity:** S3 — the fmt gate cannot tell "everything is formatted" from "no file was looked at"; only a missing path is an error

**Found:** 2026-12-09, the RV-6 audit of `plans/backlog/AGENT_ONLY_POSITION.md` (stage A1), probed on the develop-built stage 1 at `c0f1d5d87` (`v86-p1p4-final`).

`yo check`, `yo fix`, `yo effects` and `yo verify` answer a directory with no `.yo` file with `yo: error: <cmd>: no .yo files found at <path>` and rc 1. `yo fmt` does not.

## Reproducer

```sh
mkdir -p tmp/rv6/empty tmp/rv6/onlytxt && cd tmp/rv6
printf 'hi\n' > onlytxt/readme.txt
printf 'x :: 1;\n' > plain.yo
yo fmt --check empty         # (no output) rc=0
yo fmt --check onlytxt       # (no output) rc=0
yo fmt --check plain.yo      # (no output) rc=0
yo fmt --check nonexist.yo   # Path does not exist: nonexist.yo   rc=1
yo check empty               # yo: error: check: no .yo files found at empty   rc=1
```

The first three are indistinguishable from each other: no line says how many files were checked.

CI's gate is `"$S1" fmt --check ./std ./tests ./src ./docs ./plans ./.github ./README.md $(git ls-files 'issues/*.md')` (`.github/workflows/test.yml`). A path that exists and holds nothing the formatter reads (a directory renamed, a glob that expands to a directory of other files) passes.

## Root cause

`fmt` reports only the files it found unformatted. It keeps no count of the files it inspected, so a zero has no exit code of its own.

## Fix sketch (not done in the audit lane)

`yo fmt` prints `fmt: N file(s) checked, M unformatted` (a line on stderr in `--check` mode), and a path argument that yields zero files is `yo: error: fmt: no .yo or .md files found at <path>` with rc 1, as `check` does. The multi-path form fails if any path is empty.

**The test the fix adds:** `tests/cli-cases/fmt-check-an-empty-directory` and `fmt-check-a-directory-of-text-files` (rc 1, the error line), beside the existing `fmt-*` cases.

## Fixed

v0.2.87, lane rv6. `find_yo_format_files` (src/formatter.yo) fails a path argument that yields no `.yo`/`.md` file (`fmt: no .yo or .md files found at <path>`, rc 1), and `yo fmt --check` prints `fmt: N file(s) checked, M unformatted` on stderr, so a clean run is no longer silent. Cases: `fmt-check-an-empty-directory-is-an-error`, `fmt-check-a-directory-of-text-files-is-an-error`, `fmt-check-says-how-many-files-it-checked`; `fmt-check` and `fmt-write` re-recorded.
