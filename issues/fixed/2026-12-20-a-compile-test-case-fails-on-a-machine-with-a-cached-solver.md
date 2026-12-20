# `tests/internal/compile.test.yo` fails one case on a machine with a cached solver: its scratch program is compiled under the repository's `spec-baseline.tsv`

**Severity:** S3 — a local Tier 1 run of `tests/internal/compile.test.yo` reports `1 failed` on any machine where `yo verify` has fetched Z3 into `~/.cache/yo/solvers`, on a tree that is otherwise green; CI's tree-built test jobs install no solver, so develop's battery does not see it.

- Filed: 2026-12-20 (lane loop-clauses-impl, running the file as a Tier 1 gate for [`VERDICTS-123`](../../plans/verdicts/VERDICTS-123-loop-clauses-in-the-head.md)).
- Status: fixed (2026-12-20) — the case's scratch dir is a `TempDir` under the system temp directory, outside the repository.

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

The file's other scratch cases (`tmp-asan-probe-it`, `tmp-long-fn-name-it`, `tmp-code-spill-check-it`, `tmp-code-spill-own-it`) pass with the solver present: their fixtures' functions owe nothing (transparent bodies, or `main`).

## Options

1. The test compiles its fixture outside the repository (a temporary directory), as the standalone run above does.
2. The test runs its compile with no solver (`YO_Z3_PATH` naming no file), as the cli-case harness does for a hermetic case.
3. The fixture's two functions state an `ensures`.

## Fix

Option 1 landed. The case's scratch directory is now `TempDir.new(io)` (the system temporary directory, `$TMPDIR` else `/tmp`, outside any repository) instead of `<cwd>/tmp-venum-drop-it`, and the case removes the fixture's files with `remove_dir_all` at its end (a `TempDir`'s `Drop` removes only an empty directory). The fixture's bytes are unchanged, so the emitted C the case inspects (one drop definition, at most two `VEHOLD` case labels) is unchanged. No manifest above the temp directory means no `spec-baseline.tsv` governs the fixture, and the written-spec rule cannot fire.

Option 3 was probed and not taken. A clause over `n` alone is either false (`ensures(n >= 0)` with no `requires`) or, with `requires(n >= 0)`, trivial and rejected (`a trivial ensures claims nothing`). A clause over the result `ve_make` returns needs a helper that reads the tag (`ve_is_none`, with `ensures(ve_is_none(&r) == (n > i32(3)))`): that compiled in the repository (rc 0, one drop definition, one `VEHOLD` label), but it adds the helper, the emitted run-time `ensures` assert and contract temporaries to the C the case guards, so the fixture would no longer be the program the original case measured. Option 2 (no solver) points the case away from the state a user's compile runs in: with a cached solver the rule does judge a program compiled under a repository.

Test: `tests/internal/compile.test.yo`, case `a value enum's drop and dup are one function each, not a switch per site`. Before the fix: `5 passed / 1 failed` with the solver reachable (reproduced on the pristine head, stage 1 of `a29c73d542`). After: `6 passed / 0 failed` with the cached solver reachable and `6 passed / 0 failed` with `YO_Z3_PATH=/nonexistent`, both on the lane's stage 1.
