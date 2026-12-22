# The origin totality audit skips thirteen test files renamed to kebab-case

**Severity:** S3 — a CI gate checks less than it says. No compiler behaviour is wrong.

Found 2026-12-22 by lane `v92-v122q2`, reading the script.

`scripts/check-origin-sinks.sh --totality` says it audits "the language tests that name a reference". Its globs are the snake_case names: `tests/ref_*.test.yo`, `tests/local_borrows*.test.yo`, `tests/impl_ref*.test.yo`, `tests/origin_*.test.yo` and `tests/for_macro_borrow*.test.yo`. The files became kebab-case in #2016 (2026-11-20). A glob that matches nothing stays a literal, and `[ -f "$t" ]` drops it without a message. Only `tests/async-await.test.yo` and `tests/origins/*.test.yo` are left of the language tests.

Skipped today: `for-macro-borrow`, `impl-ref`, `local-borrows`, `origin-holder-derive`, `ref-binding`, `ref-borrow-invalidation`, `ref-closure-capture`, `ref-field-borrow`, `ref-local-binding`, `ref-of-ref`, `ref-params`, `ref-payload-binding` and `ref-return-ban` (all `tests/*.test.yo`).

## Fix

Fixed 2026-12-22. The globs are kebab-case, and a glob that matches no file fails the audit and names itself, so
the next rename is loud. Checked by pointing one glob at its old name: rc 1.

The thirteen files were audited with the release's code (`9b0d753442`): 0 findings in each, so the gate was
narrower than it said and hid nothing.
