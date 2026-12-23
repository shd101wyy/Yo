# A CRLF `yo.lock` breaks `yo install` on Windows and the retry self-poisons

**Severity:** S3 (a fresh clone with `core.autocrlf=true` — the Windows git default — cannot install
until the lock is rewritten with LF endings by hand)

Filed from the v0.2.79 README-projects sweep (tetris_yo's fresh clone), 2026-11-17. Measured on the
v0.2.78 seed (the lock blob itself is LF; the working-copy checkout is CRLF).

## Repro

```text
$ git clone <any yo project with a yo.lock>   # on Windows, core.autocrlf=true
$ yo install
Note: yo.lock: TOML error: unexpected character 13 at byte 83 — regenerating it.
yo: error: file or directory already exists        # a yo.lock.tmp is left behind
```

Deleting `yo.lock.tmp` does not help (the retry regenerates and fails the same way). Rewriting the
working copy's `yo.lock` with LF endings fixes install immediately.

## Root cause

Two separate mistakes.

1. `yo.lock` begins with a comment, and `std/encoding/toml` ended a comment only at LF: the CR of a CR LF was a
   character of the comment, and TOML allows no control character there. The CR LF of every other line was already
   accepted.
2. The regenerated lock is written to `yo.lock.tmp` and renamed over `yo.lock`, and std's `rename` does not replace
   an existing file on Windows: `issues/fixed/2026-12-23-rename-does-not-replace-an-existing-file-on-windows.md`.

## Fix

A comment ends at LF or at CR LF (`skip_spaces_comment`, `std/encoding/toml.yo`), so a CR LF lock is read and
nothing is regenerated. The second mistake keeps its own issue: it also stops a lock that has to change.

Tests: `tests/encoding/toml.test.yo` (a comment before a CR LF, a lone CR in a comment) and the CLI case
`crlf-manifest-and-lock`, which printed "TOML error: unexpected character 13 at byte 83 — regenerating it." on
Linux too before the fix.
