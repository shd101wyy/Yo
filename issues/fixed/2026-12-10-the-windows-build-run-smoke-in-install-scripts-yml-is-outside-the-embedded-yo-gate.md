# The Windows `yo build run` smoke in `install-scripts.yml` is outside the embedded-Yo gate, and E-6c-2 breaks it

**Severity:** S3 — CI plumbing: the async program the Windows install job builds is compiled by no per-PR gate, and it uses the two-argument `io.spawn(f, io)` and `io.await(f, io)` that ERRORS_AS_VALUES E-6c-2 (v0.2.87) rejects, so the workflow's first run against that release fails at `yo build run`.

Found 2026-12-10 while counting the `h.await(io)` sites for `plans/backlog/USER_DEFINED_IO_EXECUTORS.md` §16.9. `origin/develop` `3882a2ec3`; the v0.2.86 seed; the E-6c-2 lane's stage 1 (branch `v0287/e6c2`, `adf578f11`).

## Reproducer

`.github/workflows/install-scripts.yml`, job `install.ps1 (windows-x64)`, step "The bundle's own runtime runs — yo init + yo build run", writes this program to `src/main.yo` and builds it with the release it has just installed. As `tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
{ sleep } :: import("std/time/sleep");
{ Duration } :: import("std/time/duration");

main :: (fn(io : Io) -> unit)({
  h := io.spawn(sleep(Duration.from_millis(i64(5)), io), io);
  io.await(sleep(Duration.from_millis(i64(1)), io), io);
  h.await(io);
  println("installed ok");
});

export(main);
```

With the v0.2.86 seed it passes (E-6a accepts both spellings):

```text
$ yo check tmp/fixme.yo --std-path ./std
check: tmp/fixme.yo — evaluator OK
```

With the E-6c-2 lane's stage 1 and its std:

```text
$ yo check tmp/fixme.yo --std-path <v0287/e6c2>/std
error[E0603]: Argument count mismatch: expected 2 arguments, got 3
  --> tmp/fixme.yo:6:10
  |
6 |   h := io.spawn(sleep(Duration.from_millis(i64(5)), io), io);
  |          ^
help: run `yo explain E0603` for more information
```

The gate that exists for embedded programs does not see it. `scripts/check-embedded-yo.sh` extracts the Windows leg with

```text
awk '/^ *@.$/{f=1;next} f&&/^ *.@ \| Set-Content/{exit} f' .github/workflows/install-scripts.yml
```

and that prints the hello world of the earlier step ("Verify — compile + run a program"), five lines, because the `awk` exits at the first `'@ | Set-Content`. The workflow holds two here-strings (`grep -c "^ *@'$"` prints 2).

## Root cause

- The second here-string was added with the build-run smoke (`issues/fixed/the-published-windows-bundle-is-only-smoke-tested-with-yo-compile.md`), after `check-embedded-yo.sh` was written for one program per leg. The script's rule, "extraction that yields nothing is itself a failure", does not notice a second program it never looks for.
- `install-scripts.yml` runs only when the two installer scripts or the workflow itself change, on a schedule or by dispatch, and against the published release. So neither the E-6c-2 PR nor develop's battery compiles this program, and the branch `v0287/e6c2` leaves it as it is.

## Fix

Fixed in the PR that lands E-6c-2 (branch `v0287/e6c2`): steps 1 and 2 below. Step 3 stays with JH-B.

1. `scripts/check-embedded-yo.sh` extracts every Windows here-string of `install-scripts.yml`, and fails when it finds fewer than two.
2. The program moves to the one-argument forms, `io.spawn(f)` and `io.await(f)`, which every release since v0.2.84 accepts, in or before the PR that lands E-6c-2.
3. `USER_DEFINED_IO_EXECUTORS` JH-B later changes its `h.await(io)` to `h.await()`, once the published release carries JH-A (§16.9 counts the site).

The regression test is the gate itself: with step 1, `scripts/check-embedded-yo.sh <an E-6c-2 stage 1>` fails on today's program and passes after step 2.

Verified: with step 1 alone, `scripts/check-embedded-yo.sh` on the E-6c-2 stage 1 reports `FAIL: install-scripts.yml Windows smoke 2: does not compile` (E0603, `io.spawn(f, io)`); with step 2 it prints `ok` for both Windows programs.
