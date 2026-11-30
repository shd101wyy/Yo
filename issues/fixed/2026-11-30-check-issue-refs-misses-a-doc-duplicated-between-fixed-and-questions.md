# `check-issue-refs.sh` does not see a doc that sits in both `fixed/` and `questions/`

**Severity:** S3 — the duplicate check compares each ROOT doc's name against `fixed/`, `retired/` and `questions/` only; a doc copied from `questions/` into `fixed/` without deleting the original passes the gate (rc=0, "no duplicated docs"), so a decided question keeps its "(OPEN-DESIGN)" copy in the pile of open decisions.

- Filed: 2026-11-30, by the v0.2.81 release coordinator, from the claim check of #2175. That branch added `issues/fixed/2026-11-29-should-a-templates-format-spec-be-checked-at-compile-time.md` with its `## Decision` and did not delete the `questions/` copy; the integration chain and the coordinator's own run of the gate both read rc=0. The copy is deleted by the PR that files this doc.
- Status: FIXED (v0.2.82). CHECK 1 of `scripts/check-issue-refs.sh` collects every basename under `issues/`, `issues/fixed/`, `issues/retired/` and `issues/questions/` and reports each one that occurs in two or more of them, root or not (the separate fixed/-vs-retired/ loop is gone: the one rule covers it).
- No duplicate: no doc under `issues/` mentions a pair of one basename under `fixed/` and `questions/`.

## Reproducer

A checkout of `74f88e8b4` (develop after the v0.2.81 batch), where `issues/fixed/2026-11-29-should-a-templates-format-spec-be-checked-at-compile-time.md` exists and a file of the same basename still sits under `issues/questions/`:

```bash
bash scripts/check-issue-refs.sh; echo "rc=$?"
```

Expected: one `DUPLICATE: 2026-11-29-should-a-templates-format-spec-be-checked-at-compile-time.md exists in BOTH issues/fixed/ and issues/questions/` line, and rc=1. Actual, on 2026-11-30 at 00:33: `issues/: no duplicated docs, all cited paths resolve, every open doc triaged`, rc=0.

## Root cause

`scripts/check-issue-refs.sh:47-59` loops over `issues/*.md` (the root) and asks whether a file of the same basename exists under `fixed/`, `retired/` or `questions/`. Nothing asks those three directories about one another, and the file's header states the rule more widely than its code enforces it: "no doc exists in more than one of root/, fixed/, retired/, questions/". The `issues/ discipline` step of CI's tree-hygiene job runs this script and inherits the blind spot.

## Test

`bash scripts/check-issue-refs-test.sh` (CI's tree-hygiene job runs it before the real gate): in a scratch copy of the tree, two files of one basename under `issues/fixed/` and `issues/questions/`, expecting the `DUPLICATE` line and rc=1; a root-and-`fixed/` pair (today's case), a root-and-`questions/` pair and an unrelated pair keep today's verdicts.
