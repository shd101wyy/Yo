# `scripts/generators-corpus.sh today` is red: the `gen-` rows still record `today = E0401`, but `gen`/`yield` landed in v0.2.87

**Severity:** S3 — **Fixed on `v0289/ag0b` (2026-12-14)** — the corpus gate (`scripts/generators-corpus.sh today`) reports 64 `gen-` rows FAIL and one twin FAIL on a clean develop, so the gate cannot be used to detect a real regression in the generator corpus; no compiler behavior is wrong.

## Symptom

On `origin/develop` (`c5550a37b`, the v0.2.88 bump) with a stage 1 of that tree, `scripts/generators-corpus.sh today` ends:

```text
generators corpus (today): 199 passed, 65 failed, 1 known (each names its open issue doc)
```

63 of the 65 are `gen-` rows whose `today` column still says `E0401`, e.g.

```text
  FAIL gen-named-closure: today's check stops before the new syntax (rc=1): error[E0943]: The argument of `gen` is not a closure literal: ...
  FAIL gen-yield-types-differ: today's check stops before the new syntax (rc=1): error[E0601]: This `yield` has type `i64`; ...
  FAIL gen-capture-by-value: today's check stops before the new syntax (rc=0): no error
```

The 65th is `coro-boxed-dyn`'s twin, recorded `E0610|No method "fmt" on Yield: ...`, which the check now accepts.

## Reproducer

From the repository root, with any `yo` that carries `gen` (v0.2.87 or later):

```bash
YO=$(command -v yo) bash scripts/generators-corpus.sh today
```

The `gen-` rows fail with E0941–E0946, real codes, or `rc=0` (no error), never the `E0401` the manifest records.

## Root cause

`tests/generators/corpus.tsv` records `today = E0401` for all 64 `gen-` rows, and `scripts/generators-corpus.sh`'s `today` mode (`NEW_NAMES`, and the `E0401)` case) expects the check to stop at the first name the language lacks (`gen`, `coro`, `yield`, `Coroutine`, `CoroutineState`). That was true when the corpus was recorded (v0.2.81/v0.2.83, before G-1). GENERATORS G-1b ([#2417](https://github.com/shd101wyy/Yo/pull/2417), v0.2.87) landed `gen` and `yield` and their body rules E0941–E0946; the `gen-` rows' `today` column was not re-recorded in that PR, and `E0941`–`E0946` are not the `E0401` the `today` case accepts. The `coro-` rows still reach E0401 (`coro` has not landed), so they pass.

## Fix (as landed)

The 64 `gen-` rows' `today` column is re-recorded from a `yo check` run of the v0.2.88 seed (`rc=0` is `ACCEPT`, otherwise the first error code), `coro-boxed-dyn`'s twin is re-recorded `run` (the check accepts it and it compiles and exits 0), and `scripts/generators-corpus.sh`'s `today` case accepts an `E<code>` a landed rule gives and `ACCEPT`, failing a row whose first error differs from the recorded one. The run ends `generators corpus (today): 311 passed, 0 failed, 1 known`.

## Fix (as proposed)

Re-record the `gen-` rows' `today` column from a run of the G-1b-capable tree (each row's first error code, or `rc=0` → `ACCEPT`), and extend `scripts/generators-corpus.sh`'s `today` case to accept the codes a landed rule now gives (`E0941`–`E0946` and the real codes the rows now reach), or teach it a per-row expected code. The `target` mode already accepts `E0941`–`E0946` via `RULE_CODES`. A row whose verdict a later PR lands keeps its deferral.

## Test

The gate is the test: after the re-record, `bash scripts/generators-corpus.sh today` ends `... 0 failed` on develop. This lane (AG-0b) records its own `agen-` rows' `today` from a run and does not touch the `gen-` rows (another lane owns them).
