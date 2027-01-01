# A build file sees the host's platform when `yo build --target` names another

**Severity:** S2 — a `build.yo` that chooses a library or a name by `platform` takes the host's branch in a cross build, with no message. A `-D` option is the way around it.

**Status: FIXED** (2027-01-01, VERDICTS-142 A1). As the ruling says: `platform` stays the host's in a build file, and `build.target` and `build.platform_of(triple)` tell it what the build is for. Test: `tests/cli-cases/build-target-in-a-build-file`.

**Found:** 2027-01-01, for the ruling on issue #3137, whose example chooses its C sources this way.

## Reproducer

```yo
build :: import("std/build");
{ platform, Platform } :: import("std/process");
nm :: cond((platform == Platform.Windows) => "saw-windows", true => "saw-another");
app :: build.executable(.{ name : nm, root : "./src/main.yo" });
install :: build.step("install", "all");
install.depend_on(app);
```

```text
$ yo build --dry-run --target x86_64-pc-windows-gnullvm      # on Linux
[dry-run]   artifact saw-another
```

The manual says "When cross-compiling, `platform` and `arch` return the target platform, not the host" ("Platform Detection in Code"). That is true of the program and
not of the build file.

## Cause

The build file is evaluated for the host, and `--target` replaces each artifact's target afterwards (`effective_target`, `src/build-runner.yo`). Nothing in
`std/build` holds the triple of `--target`; `target_host` is the host's.

## Fix

Decided in VERDICTS-142: a build file is a program of the host, so `platform` stays the host's there and the manual says so. `build.target` is the triple of
`--target`, or the host's without it, and `build.platform_of(triple)` its `Platform`.
