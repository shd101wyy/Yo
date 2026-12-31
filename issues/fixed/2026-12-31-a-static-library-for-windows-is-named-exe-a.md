# A static library for a Windows target is named `libfoo.exe.a`

**Severity:** S3

```text
$ yo compile lib.yo --static-library --target x86_64-pc-windows-gnullvm -o libhello
$ ls
libhello.exe.a
```

An output name without an extension gets `.exe` for a Windows target. The static-library path adds `.a` after that. A name with an
extension (`-o libhello.a`) is left alone. `build.static_library` passes `lib<name>`, and the build then links `lib<name>.a`, which
is not there.

**Found by** the gate G-T of the bundled toolchain on Windows, x64 and arm64 (run 52880472449: `FAIL: no libhello.a`).

> **Fixed 2026-12-31:** only an executable gets `.exe` (`src/cli.yo`). The CLI case `cc-bundled-runs-the-toolchain` builds one, and
> `scripts/toolchain/gate-windows.sh` does on Windows.
