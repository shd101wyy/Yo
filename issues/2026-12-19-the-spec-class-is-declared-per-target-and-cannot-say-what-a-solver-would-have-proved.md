# Without a solver the spec class is dropped with the tasks

**Severity:** S3. `_run_contract_verification` (`src/cli.yo`) returns before `verify_and_strip_tasks` when no
solver runs, taking every task and `SpecOnlyFn` out of their registries. A solver-less `yo check`, `yo compile`
or `yo build` therefore reports no `spec_class` at all: `unspecified` functions that a package's baseline gates
on are not counted, and a package under D11a's written-spec rule passes with no finding until a solver is
present. CI's two proving gates pass `--require-solver` (S6a review S2-4), so CI catches it; a local or
third-party gate does not. Found reading the S6a code during the GLM-5.4 review
(`~/Workspace/Yo-wt/v0273/reviews/GLM-S6A-REVIEW-2026-12-18.md`, Q1/Q2; the load-error half is fixed in S6a).

## Reproducer

A package with `spec-baseline.tsv` beside `yo.toml` and a function with no contract and no line:

```text
HOME=/tmp/empty YO_OFFLINE=1 yo check lib.yo
verify: no Z3 solver found — contracts keep their runtime asserts, so nothing is proved. …
```

rc 0, no `unspecified` finding; the same run with `--require-solver` fails, and with a solver fails on the
baseline rule.

## Root cause

`cli.yo` `_run_contract_verification`: on the solver-unusable branch it drops `tasks` and `pending_spec_only_fns`
(deliberately: nothing is proved or classed without a solver). Classing a function needs no solver except for
the `transparent` probe and the `trivial` probe; a solver-less run could still class `unspecified` by shape
(no `ensures`) and fail the baseline rule, which is what D11a item 9 asks.

## Fix (not in S6a)

On the solver-unusable branch, before dropping, run the shape-only class pass (`_classify_specs` without the
`transparent` probe, treating every `trivial` probe as unprobed) and fail a package under D11a's rule for each
`unspecified` function not in its baseline. Left out of S6a: the branch's contract with G6 is one line and no
findings without a solver, and the two CI gates already require one.
