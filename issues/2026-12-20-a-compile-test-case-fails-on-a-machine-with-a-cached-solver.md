# `tests/internal/compile.test.yo` fails one case on a machine with a cached solver: its scratch program is compiled under the repository's `spec-baseline.tsv`

**Severity:** S3 — a local Tier 1 run of `tests/internal/compile.test.yo` reports `1 failed` on any machine where `yo verify` has fetched Z3 into `~/.cache/yo/solvers`, on a tree that is otherwise green; CI's tree-built test jobs install no solver, so develop's battery does not see it.

- Filed: 2026-12-20 (lane loop-clauses-impl, running the file as a Tier 1 gate for [`VERDICTS-123`](../plans/verdicts/VERDICTS-123-loop-clauses-in-the-head.md)).
- Status: open.

## Symptom

```text
$ YO_TEST_LEAK_VERDICT=0 yo-out/x86_64-unknown-linux-gnu/bin/yo test ./tests/internal/compile.test.yo --std-path ./std --parallel 1 -v --compile-timeout-ms 2400000
  ✗ a value enum's drop and dup are one function each, not a switch per site
    Test failed with exit code 256
      n/a      fn@tmp-venum-drop-it/fx.yo:3 [verify+] — no contracts; body outside the verifiable subset: untyped expression
        error: ve_make has no written spec: it returns a value or takes a `&mut` parameter, states no ensures that counts, is not read as its definition, and no trait specifies it; write an ensures, or add the line `tmp-venum-drop-it/fx.yo	ve_make` to <repo>/spec-baseline.tsv
      n/a      fn@tmp-venum-drop-it/fx.yo:10 [verify+] — no contracts; body outside the verifiable subset: parameter outside the integer/bool/array subset
        error: ve_count has no written spec: it returns a value or takes a `&mut` parameter, states no ensures that counts, is not read as its definition, and no trait specifies it; write an ensures, or add the line `tmp-venum-drop-it/fx.yo	ve_count` to <repo>/spec-baseline.tsv
...
5 passed
1 failed
6 total
```

## Reproducer

The test writes its fixture to `<cwd>/tmp-venum-drop-it/fx.yo` and compiles it in process (`run_compile`). The same compile from the shell, at the repository root, with the fixture the test leaves behind:

```text
$ yo-out/x86_64-unknown-linux-gnu/bin/yo compile tmp-venum-drop-it/fx.yo --emit-c --skip-c-compiler -o /tmp/fx --std-path ./std   # Z3 in ~/.cache/yo/solvers
    error: ve_make has no written spec: ...
rc=1
$ YO_Z3_PATH=/nonexistent yo-out/x86_64-unknown-linux-gnu/bin/yo compile tmp-venum-drop-it/fx.yo --emit-c --skip-c-compiler -o /tmp/fx --std-path ./std
verify: solver path '/nonexistent' does not exist — contracts keep their runtime asserts, so nothing is proved. ...
rc=0
$ cd /tmp/elsewhere && yo compile fx.yo --emit-c --skip-c-compiler -o fx --std-path <repo>/std   # the same file outside the repository, solver present
rc=0
```

A binary built from another develop-based branch without the loop-clause change (`43f1c5520e`) fails the in-tree compile the same way, so the failure does not come from the branch it was found on.

## Root cause

Default-on verification (S6a, `plans/backlog/DEFAULT_ON_VERIFICATION.md`) proves a `yo compile` when a solver is found, and in a project that has a `spec-baseline.tsv` a function that returns a value and has no written spec must be named by the baseline. The test's scratch directory is under the repository root, so the repository's own `spec-baseline.tsv` governs the fixture, and `ve_make` and `ve_count` are unspecified functions it does not name. Without a solver nothing is proved and the rule does not run, which is the state of CI's tree-built test jobs.

The file's other scratch cases (`tmp-asan-probe-it`, `tmp-long-fn-name-it`, `tmp-code-spill-check-it`, `tmp-code-spill-own-it`) pass with the solver present.

## Options

1. The test compiles its fixture outside the repository (a temporary directory), as the standalone run above does.
2. The test runs its compile with no solver (`YO_Z3_PATH` naming no file), as the cli-case harness does for a hermetic case.
3. The fixture's two functions state an `ensures`.
