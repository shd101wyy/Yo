# `scripts/check-doc-blocks.py` is named by no workflow and no script

**Severity:** S3 — a repository check that nothing runs is a check that cannot fail; its half of the job (parse-checking the Yo samples in `///` and `//!` comments) is also done by `yo fmt --check`, so either it is wired in or it is a dead file.

- Filed: 2026-12-17 from the Unison study (`plans/backlog/UNISON_ADOPTION_CANDIDATES.md` §9, F7; UN26). Checked by `grep` over the tree on 2026-12-17.
- Status: open.

## What was checked

`scripts/check-doc-blocks.py` has a usage line (`scripts/check-doc-blocks.py [--yo PATH] [ROOT ...]`, default roots `std src`) and reports `PARSE` failures (exit 1) and `PARENS` nits. A search of `.github/`, `scripts/`, `build.yo` and the docs finds no workflow step or script that runs it; the only mentions are a fixed issue's text (`issues/fixed/formal-verification-doc-abs-example-is-refuted.md`) and an archived plan (`plans/archive/PARALLELISM_SOUNDNESS.md`: "The docs corpus gate is parse-only (`scripts/check-doc-blocks.py`)"). The script's own docstring says `yo fmt` is "NOT usable as the parse oracle" (measured 2026-09-15), while the Unison study's probe `p11` found that `yo fmt` does reject a block with an unbalanced parenthesis, so the two claims should be reconciled.

## Fix direction

Either wire it into CI as the parse half of UN26 (`yo test` compiling each doc-comment block is the larger design: `issues/2026-12-17-yo-doc-and-yo-context-publish-an-example-that-does-not-type-check-and-a-dead-link-with-exit-zero.md`), or delete it and its mentions. Decide when UN26 is scheduled; do not leave it unreferenced.

## Test

Lands with the fix: if wired, the CI step itself (a fixture block with an unbalanced parenthesis must fail the job); if deleted, `scripts/check-issue-refs.sh` stays green with no reference to the file.
