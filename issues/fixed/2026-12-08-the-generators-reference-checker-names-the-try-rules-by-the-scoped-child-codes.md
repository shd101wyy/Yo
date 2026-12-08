# The generators reference checker names the `try` rules by the scoped-child codes

**Severity:** S3 — the G-0 reference checker and its corpus expect E0939 and E0940 for the `try` rules, which `yo explain` gives to `io.spawn_scoped` (E0939) and to a rule AFA-7 deletes (E0940).

**Found by:** ALLOCATION_FREE_ASYNC AFA-7, while deleting E0940 (`io.spawn_scoped` in a body whose row is not `Io`): `git grep E0940` found it in `tests/generators/`.

## Reproducer

```bash
git grep -n "E0939\|E0940" -- tests/generators scripts/generators-corpus.sh
yo explain E0934   # `try` that cannot unwrap or cannot return
yo explain E0935   # `try` whose error converts through no `From`
yo explain E0939   # `io.spawn_scoped` outside an `io.async` body
```

## Error

`tests/generators/model.yo` fails a `try` on neither a `Result` nor an `Option` (and on a channel of the other kind) with `"E0939"`, and an error that converts through no `From` with `"E0940"`. The corpus rows `gen-try-on-option`, `gen-try-no-from` and `coro-try-non-result-return` (`tests/generators/corpus.tsv`, `model-corpus.test.yo`) expect those codes, and the model's header and `scripts/generators-corpus.sh` list them as "existing codes".

## Root cause

The model and its corpus were written against a draft numbering of the `try` diagnostics. E-1 landed them as E0934 (`E_TRY_FORM`) and E0935 (`E_TRY_ERROR_NOT_CONVERTIBLE`), and AFA-5 then gave E0936–E0940 to the allocation-free async rules. Nothing compares the model's codes with the registry, so the drift stayed.

## Fix

The model, its corpus and the script's column notes name E0934 and E0935. The corpus rows (`model-corpus.test.yo`'s `gen-try-on-option`, `gen-try-no-from`, `coro-try-non-result-return`) are the test: they now expect the codes `yo explain` gives for the same rules.
