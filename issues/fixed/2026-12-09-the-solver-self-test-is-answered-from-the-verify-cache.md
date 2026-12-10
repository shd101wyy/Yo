# The solver self-test is answered from the verify cache

**Severity:** S3 — a check that covers nothing on a warm cache. `yo verify` prints `verify: harness OK` when both self-test verdicts came from `~/.cache/yo/verify-cache`, so a solver that answers `unsat` to every query passes the test meant to catch it. It needs a solver that is wrong and still reports the pinned version, which no normal install produces.

**Status: FIXED 2026-12-09 (v0.2.87, with VCACHE-1).**

Found 2026-12-09 while probing for `plans/backlog/ANNEAL_ADOPTION_CANDIDATES.md` (AN6). `yo 0.2.85` built from `ba0b91b93` (develop's parent plus a two-file codegen fix; `src/verifier/` is develop's), Z3 5.1.0.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.Verify);

double :: (fn(x : i32, requires((x >= i32(0)) && (x < i32(100))), ensures(r == (x + x))) -> (r : i32))(
  x * i32(2)
);

export(double);
```

`tmp/fake-z3`, a stand-in that reports the real solver's version and answers `unsat` to everything:

```sh
#!/bin/sh
case "$1" in --version|-version) exec "$REAL_Z3" --version;; esac
echo unsat
```

```text
$ export YO_CACHE_DIR=$(mktemp -d) REAL_Z3=$HOME/.cache/yo/solvers/z3-5.1.0-x86_64-unknown-linux-musl/bin/z3
$ YO_Z3_PATH=$REAL_Z3 yo verify tmp/fixme.yo               # fills the cache
  ok       fn@tmp/fixme.yo:2 [verify] — 1 obligation(s) proved
verify: 1 ok, … — 1 queries, 0 cached (0%), …
verify: harness OK
$ YO_Z3_PATH=tmp/fake-z3 yo verify tmp/fixme.yo            # the stand-in, warm cache
  ok       fn@tmp/fixme.yo:2 [verify] — 1 obligation(s) proved
verify: 1 ok, … — 1 queries, 1 cached (100%), …
verify: harness OK
$ YO_Z3_PATH=tmp/fake-z3 yo verify tmp/fixme.yo --no-cache # the stand-in, no cache
  ok       fn@tmp/fixme.yo:2 [verify] — 1 obligation(s) proved
verify: 1 ok, … — 1 queries, 0 cached (0%), …
verify: harness FAILED
```

The JSON of the second run says it itself: `"self_test":[{"query":"self-test: one_plus_one_eq_2","verdict":"proved","cached":true},{"query":"self-test: one_plus_one_eq_3","verdict":["x = #x00000002"],"cached":true}]`.

With the stand-in and a warm cache, every obligation that misses the cache is answered `unsat` and reported `ok`, and the line that should say the solver is broken says `harness OK`.

## Root cause

Read in `src/verifier/driver.yo`. `verifier_harness_self_test` sends its two queries through `run_vc_query` with the run's own `cfg`, the same lifecycle as a user obligation: cache lookup first, the solver only on a miss. Its doc comment says the test exercises "the full encode → spawn → parse → cache pipeline", and the caller's comment in `src/main.yo` says it "guards against a solver that answers garbage". Both cannot hold: once the two verdicts are cached under a solver identity (the binary's `--version` output), no later run with that identity spawns the solver for them.

## Fix

The self-test runs with the cache off, whatever the run's `cfg` says: a copy of `cfg` with `no_cache : true` for the two queries, about 30 ms at the measured 12 to 14 ms per solver start. A second, separate test may check that a stored verdict reads back.

The fixing PR adds the test: with a warm cache and a solver stand-in that answers `unsat` to every query, `yo verify` must print `harness FAILED` and exit non-zero.

## Fix (2026-12-09)

`verifier_harness_self_test` runs its two queries with a copy of the run's config whose `no_cache` is true (and its doc comment now says the self-test never touches the cache), so it spawns the solver on every `yo verify`. Tests: `tests/cli-cases/verify-self-test-never-reads-the-cache` (a stand-in solver `smart-z3.sh` with two moods: `good` answers the self-test as Z3 does and warms the cache on the first run; the file `mode` is then switched to `lying`, which answers `unsat` to every query under the same version string, and the second `yo verify` must print `verify: harness FAILED` and exit non-zero; before the fix it printed `harness OK`), and `tests/internal/verifier.test.yo` ("the harness self-test never reads or writes the verify cache"; the old "second run is a cache hit" test used the self-test and now uses an ordinary query).
