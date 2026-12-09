# The solver self-test is answered from the verify cache

**Severity:** S3 — a check that covers nothing on a warm cache. `yo verify` prints `verify: harness OK` when both self-test verdicts came from `~/.cache/yo/verify-cache`, so a solver that answers `unsat` to every query passes the test meant to catch it. It needs a solver that is wrong and still reports the pinned version, which no normal install produces.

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
