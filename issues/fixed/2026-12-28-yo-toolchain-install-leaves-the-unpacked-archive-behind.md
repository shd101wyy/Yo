# `yo toolchain install` leaves 184 MB behind in its toolchains directory

**Severity:** S3
**Status:** fixed (2026-12-28)

## Found

By the first install from a real archive (BUNDLED_TOOLCHAIN S1). `<prefix>/lib/yo/toolchains/` then had two entries:

```text
194M  22.1.8-1
184M  yo_tmp_SgZBn2      toolchain.tar alone
```

`yo toolchain install <file>`, `yo toolchain install` and the fetch on first use all do it, once for each run. The fetch
leaves the downloaded archive (32 MB) in the system's temporary directory as well.

## Cause

`install_toolchain_file` and `fetch_toolchain` (`src/toolchain.yo`) relied on the drop of `TempDir`. That drop is an
`rmdir`, as `std/fs/temp.yo` says: it takes only an empty directory away, and its error is ignored.

## Fix

Both call `remove_dir_all` on their directory, after a failure too, as the version cache does.
`tests/internal/toolchain.test.yo`, "an archive is unpacked only when it has the pinned hash", lists the directory after
two installs and a refused one.
