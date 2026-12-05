# Checking the `lsp-protocol` internal test takes more than twenty minutes, so its `yo test` run misses a two-hour limit

**Severity:** S3 (tooling, performance). Nothing miscompiles. A Tier 1 gate cannot finish on the shared box: `tests/internal/lsp-protocol.test.yo` (and `check-watch.test.yo`) do not compile within the runner's limit, so a lane reports them as "not run".

- Filed: 2026-12-05 by lane v84-e3d (ERRORS_AS_VALUES E-3d).
- Related: `issues/2026-10-26-the-test-runners-10-minute-compile-timeout-no-longer-covers-compile-test-on-a-loaded-box.md`. That issue is the 600 s default. This one does not finish even with a two-hour limit.

## Measurements

The binary is a stage 1 built from E-3d `96b4d43a2` (develop `8a177c296` + E-3d) with the v0.2.83 seed (`yo build --std-path ./std --cc clang`). The box is the shared 96 GB WSL2 machine, load average about 18.

| Run | Tree | Result |
| --- | --- | --- |
| `yo check tests/internal/lsp-protocol.test.yo --std-path ./std` | develop `8a177c296` | stopped at 1212 s, 1.79 GB RSS, not finished |
| the same | E-3d `96b4d43a2` | stopped at 1212 s, 1.79 GB RSS, not finished |
| `yo test tests/internal/lsp-protocol.test.yo --compile-timeout-ms 7000000` (`timeout 7200`) | E-3d `96b4d43a2` | rc 124 after 2 h |
| `yo check tests/internal/check-watch.test.yo --std-path ./std` | E-3c `7e9f4db09` and E-3d | rc 124 at 1500 s, 1.6–1.7 GB, both trees |

On the same runs, the other internal files compile in 1–20 minutes:

- `fetch` 18 passed
- `formatter` 60 passed
- `install-command` 20 passed
- `lock-file` 17 passed
- `doc-command` 3 passed
- `context-index` 8 passed

Lane v84-e4a ran `lsp-protocol` 26/26 on its own stage 1 within about 25 minutes the same morning. So the cost depends on the binary, the tree or the load, and that has not been separated.

## Root cause

Not reduced. Both slow files import `src/module-manager.yo`, and through it the whole evaluator. So do `context-index` and `doc-command`, which finish, so the import alone does not explain it. A profile (`yo check --profile`) of the two files against `context-index.test.yo`, with the same binary, is the next step.

## Workaround

CI's faster runners cover these files in develop's battery. Locally, report them as not run, together with this measurement.
