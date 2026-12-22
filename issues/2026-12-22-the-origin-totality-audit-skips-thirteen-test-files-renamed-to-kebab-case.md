# The origin totality audit skips thirteen test files renamed to kebab-case

**Severity:** S3 — a CI gate checks less than it says. No compiler behaviour is wrong.

Found 2026-12-22 by lane `v92-v122q2`, reading the script.

`scripts/check-origin-sinks.sh --totality` says it audits "the language tests that name a reference". Its globs are the snake_case names: `tests/ref_*.test.yo`, `tests/local_borrows*.test.yo`, `tests/impl_ref*.test.yo`, `tests/origin_*.test.yo` and `tests/for_macro_borrow*.test.yo`. The files became kebab-case in #2016 (2026-11-20). A glob that matches nothing stays a literal, and `[ -f "$t" ]` drops it without a message. Only `tests/async-await.test.yo` and `tests/origins/*.test.yo` are left of the language tests.

Skipped today: `for-macro-borrow`, `impl-ref`, `local-borrows`, `origin-holder-derive`, `ref-binding`, `ref-borrow-invalidation`, `ref-closure-capture`, `ref-field-borrow`, `ref-local-binding`, `ref-of-ref`, `ref-params`, `ref-payload-binding` and `ref-return-ban` (all `tests/*.test.yo`).

## Fix

Open. Spell the globs in kebab-case, and make a glob that matches no file a failure, so the next rename is loud. Run the audit over the thirteen files first: whether they give 0 findings is not known.
