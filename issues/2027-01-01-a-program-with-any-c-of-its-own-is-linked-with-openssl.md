# A program with any C of its own is linked with OpenSSL

**Severity:** S2 — a program that links one C library, or declares one C function, needs `libssl` and `libcrypto` at run time, without using them. A macOS program built where Homebrew's OpenSSL is installed names `/opt/homebrew/opt/openssl@3/lib/libssl.3.dylib` and does not start on a Mac without it.

**Found:** 2027-01-01, by `otool -L` in the gate of VERDICTS-142 A1.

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

## Fix direction

Let the linker leave out what nothing uses, for these two alone: `-Wl,--push-state,--as-needed -lssl -lcrypto -Wl,--pop-state` with GNU ld and lld, and
`-Wl,-dead_strip_dylibs` with Apple's. Then a program that does use them is linked as before. A test reads the `NEEDED` entries of a program with an archive that
uses none of it, and of one that does.
