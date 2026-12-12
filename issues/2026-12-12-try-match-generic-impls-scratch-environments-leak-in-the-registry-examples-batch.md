# `try_match_generic_impl`'s scratch environments leak in the registry-examples batch

**Severity:** S3 — a small leak in the compiler: about 450 bytes over the
whole `tests/internal/diagnostics-registry-examples.test.yo` batch. It is
invisible in CI, because CI runs `tests/internal` with
`YO_TEST_LEAK_VERDICT=0`. It fails that file when the leak verdict is on.

- Filed: 2026-12-12 by lane `gen23` (v0.2.88, GENERATORS G-2). It was found
  on `v0288/gen2`, whose generic-impl matcher fix and prelude
  `Box(I) <: Iterator` impl make this path run.
- Status: open. The leak is attributed to an allocation site, not yet to
  the clone that is never dropped.

## Reproducer

Run `tests/internal/diagnostics-registry-examples.test.yo` with the leak
verdict on (the default for `yo test`). Use a stage 1 of `v0288/gen2` and set
`ASAN_SYMBOLIZER_PATH` to an `llvm-symbolizer`:

```sh
yo test tests/internal/diagnostics-registry-examples.test.yo --std-path ./std --parallel 1 -v --compile-timeout-ms 3600000
```

The test's own assertion passes. LSan then reports these direct leaks, which
develop `047cb10d1` (the same binary, the develop tree) does not report:

```text
Direct leak of 144 byte(s) in 9 object(s) allocated from:   (twice)
Direct leak of 80 byte(s) in 5 object(s) allocated from:    (twice)
  #1 __yo_rc_alloc / #3 __yo_new___yo_t_12519967285332831811
  #5 make_environment      (yo_id_250164907365681962000000)
  #6 snapshot_env          (yo_id_14846147008707212712000000)
  #7 try_match_generic_impl (yo_id_15978206545002064202000000), at its two snapshots
  #8 … method lookup through the generic impls (yo_id_3042232118546448829000000, yo_id_18200788155002239062000000)
```

The batch's other leaks are on develop too: 4064 B in 127 objects through the
evaluator's recursion, among others.

## Root cause (partial)

The two leaked objects of each pair are `try_match_generic_impl`'s
`unify_env` and `given_scratch` (`src/evaluator/values/impl.yo`): the two
return addresses in frame #7 are those two `snapshot_env` calls. In the
emitted C (`yo compile src/main.yo --emit-c`), every `return` after
`given_scratch` is declared drops both, the new trait-argument early return
included. So one of the environments is cloned somewhere that never drops it.
The candidates are:

- the result of `synthesize_types`, whose `expected_env` and `given_env`
  `match_env` shares;
- the where-clause adapter, which writes bindings into `match_env`.

These are reached more often now that `Box(I) <: Iterator` is in the prelude.
The next step is to keep the batch (`YO_KEEP_BATCH=1`) and count the
environments' references at the return.
