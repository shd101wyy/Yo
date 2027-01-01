# A program with any C of its own is linked with OpenSSL

**Severity:** S2 — a program that links one C library, or declares one C function, needs `libssl` and `libcrypto` at run time, without using them. A macOS program built where Homebrew's OpenSSL is installed names `/opt/homebrew/opt/openssl@3/lib/libssl.3.dylib` and does not start on a Mac without it.

**Status: FIXED** (2027-01-02, v0.2.100). **Found:** 2027-01-01, by `otool -L` in the gate of VERDICTS-142 A1.

## Reproducer

The project of `tests/cli-cases/build-c-library` (two C files that add and multiply):

```text
$ yo build && readelf -d yo-out/x86_64-unknown-linux-gnu/bin/viewer | grep NEEDED     # Linux, in the development shell
 Shared library: [libssl.so.3]
 Shared library: [libcrypto.so.3]
```

On macOS, `otool -L` of `tests/cli-cases/build-objective-c-on-macos`, whose C is one Objective-C file that uses AppKit:

```text
	/opt/homebrew/opt/openssl@3/lib/libssl.3.dylib
	/opt/homebrew/opt/openssl@3/lib/libcrypto.3.dylib
```

## Cause

`may_need_openssl` (`run_compile`, `src/cli.yo`): a header, an archive or a library that the program names may need OpenSSL and never had to say so, so
`-lssl -lcrypto` are on the link line of every such program when `pkg-config` finds OpenSSL. The linker then records both, used or not.

## Fix

A program that calls std's TLS runtime is linked as before. For one that only may need OpenSSL (`_openssl_if_used_words`, `src/cli.yo`):

- **Linux:** `-Wl,--as-needed -lssl -lcrypto -Wl,--no-as-needed`, after the program's own libraries. Measured with small programs: ld.bfd 2.44, gold, lld 21, mold 3.0 and
  `zig cc` 0.16 take it, leave out both for a program that uses neither, and keep what is used, by an archive too and under LTO. `--push-state`, the first idea, is an
  error for `zig cc`. In front of an archive that calls SHA256 the same words fail with ld.bfd, "undefined reference", so the place on the line is a part of the fix. In a static musl
  link (the bundled toolchain, `zig cc`) they change nothing.
- **macOS:** the line gets `std/crypto/openssl-if-used.s`, an object whose two `.linker_option` lines ask for the libraries. Apple's `ld`, `ld-classic` and lld 21
  name such a library only if something uses it. `-dead_strip_dylibs`, the first idea, holds for the whole line: it also took AppKit out of a program that finds
  `NSWindow` by `objc_getClass`, which then answered nil.
- `zig cc` on macOS does not read `.linker_option` and stays as it was: [the open issue](../2027-01-02-zig-cc-on-macos-names-openssl-used-or-not.md).

**Tests:** `tests/cli-cases/a-program-names-openssl-only-if-it-uses-it` builds a program that uses neither, one whose archive calls libcrypto and one that calls std's TLS, runs
them and reads which libraries they name; `tests/cli-cases/openssl-is-linked-for-a-program-that-may-need-it` has the words of the command.
