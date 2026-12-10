# A committed diff3 base marker passes the tree-hygiene conflict check

**Severity:** S3 — a half-resolved merge ships stale text into a tracked file (here `plans/ROADMAP.md`) with every check green; no code is affected, and the next editor of the file meets a conflict-shaped hunk.

- Filed: 2026-12-10 by lane v87-gcm3, rebasing onto develop `30e942a90`.
- Status: fixed. The stray lines in `plans/ROADMAP.md` were removed by #2399 (E-6c-2's rebase); `test.yml`'s step now matches `^(<{7}|\|{7}|>{7}) ` (the reproducer above is indented so it is not itself a marker).

## Reproducer

On develop `30e942a90` (#2398, RM-4), `plans/ROADMAP.md` line 28 is a diff3 base marker followed by the base side of
the conflict, a second, stale `| v0.2.87 | …` row:

```text
  | v0.2.87 | ERRORS_AS_VALUES E-6c-2 … RM-4 (built: `ExprInfo.macro_expansion` becomes `lowered_to`, …) …
  ||||||| parent of 1c485f9a8 (refactor(lowering): RM-4 — the lowering channel is renamed (…) and audited per consumer)
  | v0.2.87 | ERRORS_AS_VALUES E-6c-2 … RM-4 (the channel rename), …
  | v0.2.88 | …
```

```bash
git show origin/develop:plans/ROADMAP.md | grep -n '^||||||| '   # 28:||||||| parent of 1c485f9a8 (...)
git grep -nE '^<{7} ' -- .                                        # nothing: test.yml's tree-hygiene step passes
```

## Root cause

`test.yml`'s tree-hygiene step ("No unresolved conflict markers anywhere in the tree") greps only `^<{7} `. With
`merge.conflictStyle=diff3` (or `zdiff3`) a conflict has a fourth marker, `||||||| <base>`, and a hand resolution
that deletes the `<<<<<<<`, `=======` and `>>>>>>>` lines but keeps the base marker and the base text leaves no
`<<<<<<<` behind. The step's comment ("the ======= and >>>>>>> middles only ever appear in its company") holds for
the two-way style only.

## Fix

Grep the base marker too: `git grep -nE '^(<{7}|\|{7}) ' -- .` (seven `|` then a space and a label is no Markdown
table row). Test: a scratch commit carrying a `||||||| x` line fails the step; the tree without it passes.
