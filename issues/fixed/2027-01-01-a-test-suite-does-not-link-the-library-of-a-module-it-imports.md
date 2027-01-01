# A test suite does not link the library of a module it imports

**Severity:** S2 — a module with `mod.link(sys)` in `build.yo` builds into an executable, and `yo build test` of the same project cannot link its tests. `yo test` has no option that names a library or a C flag, so there is no way around it in the build file.

**Status: FIXED** (2027-01-01, VERDICTS-142 A1). A suite's files are walked as a program's are, `yo build test` hands the libraries on, and `yo test` takes `-l`, `-L`, `-I`, `-D`, `--extern` and `--cflags`. Tests: `tests/cli-cases/build-c-library`, `tests/cli-cases/test-takes-the-c-options-of-compile`.

**Found:** 2027-01-01, for the ruling on issue #3137.

## Reproducer

```yo
build :: import("std/build");
mod :: build.module(.{ name : "default" });
mod.link(build.system_library(.{ name : "no-such-package-shell", fallback_lib : "./native", fallback_link : "shell" }));
app :: build.executable(.{ name : "p3", root : "./src/main.yo" });
tests :: build.test(.{ name : "tests", root : "./tests/" });
```

`src/lib.yo` is the package's default module and calls `shell_add` of `native/libshell.a`; `src/main.yo` and `tests/add.test.yo` both import it.

- The executable builds and prints 3.
- The suite fails at the link: "the batch failed to compile; this test did not run", with `shell_add` undefined.

## Cause

`attach_system_library` runs over the registry's artifacts (`src/build-runner.yo`). A `BuildTestSuite` has no list of libraries, `run_test_suite` passes
none to the child, and `yo test` accepts neither `--cflags`, `-l`, `-L` nor `--extern`.

## Fix

`yo test` takes the four options, and `run_test_suite` fills them from the modules that the suite's files import, as an executable's are. It is part of
the step NB of VERDICTS-142, and can land before it.
