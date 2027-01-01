# `build.test(.{ target : … })` is accepted and ignored — `TestSuite.target` is never forwarded to `yo test`

**Severity:** S3 — a build file that asks for a cross-target test run silently tests on the host instead; the field is documented ("Compilation target triple (defaults to host)") and does nothing. A second, smaller defect rides along: `parallel` is forwarded to a runner that ignores it (found by the 2026-12-02 build-system audit).

**Status: FIXED** (2027-01-01, VERDICTS-142 A1). `run_test_suite` passes `--target` when it is not the host's, the suite's own or the one of `yo build --target`. `parallel` stays: it is documented as accepted and without effect. Test: `tests/cli-cases/build-test-suite-target`.

## Reproducer

```toml
[package]
name = "t"
version = "0.1.0"
```

```yo
{ assert } :: import("std/assert");

test("it works", {
  assert((1 + 1) == 2, "math is broken");
});
```

(as `tests/a.test.yo`), and

```yo
build :: import("std/build");

tests :: build.test(.{ name : "tests", root : "./tests/", target : "not-a-real-triple" });
test_step :: build.step("test", "Run unit tests");
test_step.depend_on(tests);
```

```sh
yo build test
yo test ./tests --target not-a-real-triple
```

## Output (yo 0.2.82, 2026-12-02)

```text
$ yo build test   (build.yo: target : "not-a-real-triple")
  ✓ it works

Test Summary
─────────────────────────────────
1 passed
1 total
rc=0
$ yo test ./tests --target not-a-real-triple
Test Summary
─────────────────────────────────
1 failed
1 total
rc=1
```

(clang warnings elided.) The same target through the CLI is honored (and here fails, because the triple is bogus); through `build.test` it never reaches `yo test`.

## Expected

`yo build test` passes `--target <triple>` to the child `yo test`, so the two commands agree (here: both fail on the bogus triple).

## Root cause

`run_test_suite` (`src/build-runner.yo:2512-2575`) builds the child command from `--c-compiler`, `--std-path`, the root, `--exclude`, `--verbose`, `--bail` and `--parallel`, and never `--target`; `TestSuite.target` is declared at `std/build.yo:179-180`. `yo test` takes `--target` (`src/main.yo:10535`) but `-p/--parallel` is "Accepted for compatibility (v1 runs sequentially)", so the forwarded `parallel` (`std/build.yo:190-194`) changes nothing.

## Fix direction

Forward `target` (when it is not the host default). Drop `parallel` from `TestSuite` until `yo test` runs files concurrently.

## Test (to land with the fix)

A cli-case whose `build.yo` sets a bogus `target` on a suite and expects `yo build test` to fail the way `yo test --target …` does. It passes (wrongly) today.
