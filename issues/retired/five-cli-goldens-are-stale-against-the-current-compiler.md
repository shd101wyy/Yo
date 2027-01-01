# Five CLI goldens are stale against the current compiler (watch, forward-ref, and three LSP cases)

**Severity:** S3 — five CLI goldens fail on pristine develop — otherwise-clean PRs blocked

**Retired (2026-12-31):** the goldens it names pass with yo-b1c (961fe83f18).

**Status:** open when filed. Found 2026-09-17 on PR #755's full battery (run
`35245990956`, job "Self-hosted `test` subcommand (yo-self tier-1 gates)",
GATE 7): `CLIDIFF_RC=1  PASS 145  GOLDEN-DIFF 5`. Reproduced **identically on
a pristine `origin/develop` checkout at `054badf38`** with the same binary
(`YO_SELF_BIN=$(which yo) scripts/cli-diff-test.sh <the five cases>` →
`PASS 0  GOLDEN-DIFF 5`), so it is pre-existing at that tip and NOT caused by
#755 (docs-only). The develop push run for that tip was cancelled by the
concurrency rule before reaching this job, so the PR battery was the first
full run to surface it.

## The five cases (all rc=0, stdout diffs)

- `check-watch-once`
- `check-forward-ref-async-body`
- `lsp-analysis-resilience`
- `lsp-completion`
- `lsp-member-definition`

**Per-case attribution** (refined 2026-09-18 against a local full score —
see the `yo-cli-golden-env-failures` working notes):

- `lsp-member-definition` — STALE: the golden predates #713's +9 contract
  lines in `std/collections/array_list.yo`; the run reports exactly +9 lines.
- `check-watch-once` / `check-forward-ref-async-body` — STALE: the prelude
  grew after the goldens were recorded (`parsed 1255` vs `1256` top-level
  exprs).
- `lsp-completion` / `lsp-analysis-resilience` — FLAKY, not stale: the diff
  is the TAIL ORDER of impl-member completions (hash-iteration order). The
  fix is order-insensitive scoring (or sorting) in the harness, not
  re-recording — a re-record pins one arbitrary ordering.

Two clusters: the `check-watch-once` / `check-forward-ref-async-body` pair
smells of the recently merged watch/evaluator work (#747's in-process watch
semantics, the forward-ref forcing), and the three `lsp-*` cases of LSP
output drift (completion lists / member definitions changed shape). All five
RUN green (rc=0) — the recorded goldens no longer match what the compiler now
prints.

## What to do

For each case: diff the golden against the current output and decide which
side is right BEFORE re-recording — a golden is a claim, and
`scripts/cli-diff-test.sh --record` on a wrong answer just pins it. If the
new output is correct (intentional behavior change from #747 or the LSP
work), re-record with a commit message naming the PR that changed the
behavior. If not, it is a live regression and the case is doing its job.

Do NOT bulk `--record` these in a docs PR. The three stale ones need a
re-record naming the PR that changed the behavior (#713 for
`lsp-member-definition`; whichever grew the prelude for the check pair); the
two flaky LSP ones need the harness to sort completions before comparing.

Related: the same run's GATE 3 failed for a different, pre-existing reason —
[`tier1-check-std-now-requires-a-z3-solver.md`](tier1-check-std-now-requires-a-z3-solver.md).

## 2026-10-22: two of the cases are stale again on develop `c8d297cc1`

A full `scripts/cli-diff-test.sh` run with a binary built from
`c8d297cc1` plus the `--cycle-collector` branch reported two
GOLDEN-DIFFs. That branch touches neither `std/prelude.yo` nor `src/lsp/`:

- `lsp-analysis-resilience`: completion request 9 lost exactly four labels,
  `Iso`, `Isolation`, `Var` and `^`, and the remaining labels kept their
  order. These are the names #1530 deleted from the prelude, so the golden
  is stale (not the tail-order flake described above).
- `lsp-member-definition`: the go-to-definition target in `std/prelude.yo`
  moved from line 8283 to line 8260. Both goldens were last recorded by
  #1527, and #1530 is the only later change to the prelude (it deleted 113
  lines, 23 of them above that line), so this golden is stale too.

Both outputs are correct. The fix is to re-record the two goldens with a
commit message that names #1530.

Re-recorded on develop `32755b7f3` (#1532 left both outputs unchanged): request 9 lists 203 labels in the old order, and the definition target is line 8260.
