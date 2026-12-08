# CI re-solves every verify query on every run

**Severity:** S3: CI time. Verdicts are correct, but each run pays the full solver cost again.

**Status: OPEN.** Filed 2026-12-08 from `plans/backlog/DEFAULT_ON_VERIFICATION.md` §5 item 13. Its judgment is that "CI persists `<cache>/verify-cache` between runs" and "no new mechanism is needed beyond `YO_CACHE_DIR`", but no workflow does this.

## Symptom

`.github/workflows/` has no cache step for the verify cache:

```
$ git grep -n 'verify-cache' origin/develop -- .github/
$
```

The `verify` job in `test.yml` (its `harness` leg runs `yo verify ./std/spec`, `yo verify ./std/collections` and the straight-line battery) starts on a fresh runner every time. So it re-asks Z3 for every obligation, even when the push touched no contract. The same holds for `native.yml` and every other job that reaches the verifier through `yo check`, `yo compile` or `yo build`.

## Root cause

A cached verdict is valid on any machine. Since S4-1 the key carries no position or path (`issues/fixed/2026-11-15-one-inserted-line-invalidates-the-verify-cache-for-every-function-below-it.md`), and it names only:
- the epoch;
- the solver's `--version`;
- the budget;
- the canonical query.

Only reproducible verdicts are stored, so a restored entry can never answer differently from a fresh solve. The persistence step itself was simply never written.

## Recommendation

- In each job that runs the verifier, set `YO_VERIFY_CACHE_DIR` to one runner path. That variable comes from `2026-12-08-the-verify-cache-is-global-and-never-collected.md`, which moves the cache into each project's `yo-out/`. Until that lands, `YO_CACHE_DIR` serves.
- Wrap it with `actions/cache/restore@v4` and `actions/cache/save@v4`, the pattern `native.yml` and `solver.yml` already use.
- Cache key: `verify-cache-<os>-<Z3 pin>-e<VERIFIER_CACHE_EPOCH>-<run id>`, with restore-keys up to the epoch, so each run starts from the newest compatible cache and saves its own.
- Save only on `develop` pushes, so PR runs read the cache but don't evict it.

Steps that must observe a cold solve keep `--no-cache`. The `install-scripts.yml` smoke already passes it. Before wiring the cache in, audit the in-process verifier tests (`YO_TEST_Z3=1` in `tests/internal/verifier*.test.yo`) for ones that assert on a solver call being made. Each such test either gets `--no-cache` or its own empty `YO_CACHE_DIR`. Otherwise a warm cache would turn a real solver regression into a cache hit.

To keep the saved cache bounded, start each save from the restored epoch directory only: the epoch directory and `gc` from that issue drop stale epochs, and entries unused for 30 days are pruned before the save step.

## Test

The workflow change is its own check:
- a second `develop` run of the `verify` job logs `cached: proved` for the `std/spec` obligations;
- its `harness` leg's wall time drops, with before → after taken from the two runs' step timings;
- a PR that edits one `std/spec` contract re-solves only that function's obligations.
