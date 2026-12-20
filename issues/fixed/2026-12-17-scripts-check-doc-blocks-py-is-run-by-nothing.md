# `scripts/check-doc-blocks.py` is named by no workflow and no script

**Severity:** S3 — a repository check that nothing runs is a check that cannot fail; its half of the job (parse-checking the Yo samples in `///` and `//!` comments) is also done by `yo fmt --check`, so either it is wired in or it is a dead file.

- Filed: 2026-12-17 from the Unison study (`plans/backlog/UNISON_ADOPTION_CANDIDATES.md` §9, F7; UN26). Checked by `grep` over the tree on 2026-12-17.
- Status: fixed 2026-12-20 (`v0291/docsamples`, v0.2.91) — wired, not deleted.

## What was checked

`scripts/check-doc-blocks.py` has a usage line (`scripts/check-doc-blocks.py [--yo PATH] [ROOT ...]`, default roots `std src`) and reports `PARSE` failures (exit 1) and `PARENS` nits. A search of `.github/`, `scripts/`, `build.yo` and the docs finds no workflow step or script that runs it; the only mentions are a fixed issue's text (`issues/fixed/formal-verification-doc-abs-example-is-refuted.md`) and an archived plan (`plans/archive/PARALLELISM_SOUNDNESS.md`: "The docs corpus gate is parse-only (`scripts/check-doc-blocks.py`)"). The script's own docstring says `yo fmt` is "NOT usable as the parse oracle" (measured 2026-09-15), while the Unison study's probe `p11` found that `yo fmt` does reject a block with an unbalanced parenthesis, so the two claims should be reconciled.

## Fix

Wired as ONE step of `test.yml`'s existing `test` job (the job that owns the fmt gate, so the stage-2 candidate is already at hand; no new job, nothing added to `merge-gate`'s `needs:`): `python3 scripts/check-doc-blocks.py --yo "$S1" --jobs 4` over the default roots `std src`. Measured on the 32-core gate box with a tree-built stage 1, serial 887 s and `--jobs 4` 337 s for 173 blocks, under the 6-minute budget the wiring was conditional on; the `--jobs` flag (Python `concurrent.futures`, default 1) was added for it, leaving the serial behaviour and output format unchanged. `yo test` compiling each doc-comment block — the type-checking half of UN26 — stays open (`issues/2026-12-17-yo-doc-and-yo-context-publish-an-example-that-does-not-type-check-and-a-dead-link-with-exit-zero.md`).

## Test

The CI step itself: it runs on every PR against the tree's samples (`parse failures: 0` on the branch that fixed them, after the seven of `issues/fixed/2026-12-20-seven-std-doc-comment-samples-do-not-parse.md`), and a block that does not parse exits 1 and fails the job (verified locally with a scratch block carrying E0007/E0008).
