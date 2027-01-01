# The second artifact of one dependency is not found

**Severity:** S2 — a build file that links two static libraries of the same dependency stops with "defines no artifact", and the dependency's build file defines it.

**Status: FIXED** (2027-01-01, with VERDICTS-142 A1). **Found:** the same day, by the CLI case of a C library that comes with a dependency.

```yo
build :: import("std/build");
binding :: build.dependency("binding");
app :: build.executable(.{ name : "app", root : "./src/main.yo" });
app.link(binding.artifact("one"));
app.link(binding.artifact("two"));
```

```text
yo: error: Error: dependency "binding" defines no artifact "two" in binding/build.yo.
```

One artifact and an import of a module whose library the dependency's build file attaches (`mod.link`) meet the same fault with no message: the
program is compiled without the library.

## Cause

`_evaluate_dependency_build_file` (`src/build-runner.yo`) runs once for each artifact that is asked for, and once more for the modules. A module is evaluated
once in a process, so from the second time on no `build.static_library(...)` runs, and the registry of that time is empty.

## Fix

What a dependency's build file registered is kept for the whole build, by the path of the file. Test:
`tests/cli-cases/build-c-library-of-a-dependency`, where one program links two artifacts of a dependency and another one imports its module.
