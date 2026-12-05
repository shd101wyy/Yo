# Yo that CI compiles outside the checked directories kept the removed `IoExn` forms

**Severity:** S3 — CI plumbing: two required develop jobs ("Documentation website" and "Docker default-seccomp epoll fallback") were red from E-3b (#2271) on, and the informational I/O bench table could not build.

- Filed: 2026-12-05 by lane v84-devred (develop runs 47414849286 … 47499614295).
- Status: fixed on `fix/v84-devred-1`.

## Symptom

E-3b made std's `fs` and `process` operations return `Result(_, IoError)` with no `exn` parameter. Four Yo programs outside `src/`, `std/` and `tests/` still awaited them with an `IoExn` bundle. `test.yml`'s `docs-site` job (the tree's stage 1, run 47499614295):

```text
error: Effect argument does not match the future's effect bundle:
- The future's effect type: Io
- The argument's type      : IoExn
   --> scripts/build-site.yo:58:35
58 |   out := io.await(cmd.output(io), IoExn(io : io, exn : silent));
help: this future reads only an `Io`: pass the bundle's `io` field
```

The Docker job's probe, embedded in `test.yml`, failed the same way at `io.await(write_string(...), e)`. `scripts/bench/io-bench.yo` (the "Backend bench table" and "Yo vs libuv" steps, `continue-on-error`) failed at its `write_string` await. `scripts/bench/io-budget.yo` still compiled, because a `sleep` future accepts the bundle, but it carried the same dead `Exception` handler.

## Root cause

Nothing a PR's Tier 1 runs compiles these programs. `scripts/check-embedded-yo.sh` (GATE 8) covered the installer and release hello worlds and the stack probe only. `testing.instructions.md` asked for `scripts/build-site.yo` to be swept by hand, and the Docker probe was not listed anywhere. The PR batteries did fail on both jobs, but PRs merge on Tier 1.

## Fix

- `scripts/build-site.yo`: each filesystem helper returns `Result(_, AnyError)` and propagates with `try`. The body of `main` becomes `_build_site`, and `main` prints the error and exits 1. `_git` treats a process failure as `None` by matching. Each `Path.new` lends its `&String`.
- The Docker probe awaits `sleep` and `write_string` with `io` and asserts that the write succeeded.
- `scripts/bench/io-bench.yo` and `io-budget.yo` drop the handler. A failed file write or read ends the bench, as the handler's `unwind(())` did before.
- `scripts/check-embedded-yo.sh` compiles the Docker probe and the three scripts (it compiles them without running them). The instructions now list them.

## Regression test

`scripts/check-embedded-yo.sh <stage-1>` on develop 6ec9e7aec printed `FAIL: test.yml Docker default-seccomp probe: does not compile` and `FAIL: scripts/build-site.yo: does not compile` (`sites=12 failures=2`). With the fix it printed `failures=0`. `build-site` built the full site end to end (172 std modules), and `scripts/io-budget-check.sh` passed on both backends.
