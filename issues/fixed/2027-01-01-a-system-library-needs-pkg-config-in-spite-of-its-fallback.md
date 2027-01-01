# A project with a system library does not build where there is no `pkg-config`

**Severity:** S2 (`yo build` fails with a message that names nothing, on every machine without `pkg-config`: Windows, and a bare Linux or macOS)

## Reproducer

A `build.yo` with `build.system_library(.{ name : "…", fallback_lib : "…", fallback_link : "…" })` that an artifact links, and no
`pkg-config` on `PATH`. The CLI case `build-links-the-libraries-of-an-imported-module` on Windows x64 and arm64 (run 53076338263), and
on Linux with a `PATH` that has the C compiler alone:

```text
$ yo build run
yo: error: file or directory not found
```

`docs/en-US/BUILD_SYSTEM.md` says that the fallback fields are used then.

## Root cause

`is_pkg_config_available` (`src/pkg-config.yo`) starts `pkg-config --version` and looked at its exit code alone. A program that is not
there gives no exit code: the start itself is an error, and `try` handed it on. Every CI machine but Windows' has `pkg-config`.

## Fix

A `pkg-config` that cannot be started is not available, and the fallback is used. Test: `tests/internal/pkg-config.test.yo`
("without pkg-config the fallback is used").
