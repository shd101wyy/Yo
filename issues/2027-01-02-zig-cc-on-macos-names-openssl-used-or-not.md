# `zig cc` on macOS names OpenSSL, used or not

**Severity:** S3 — on macOS with `--cc zig`, a program with C of its own names Homebrew's `libssl` and `libcrypto` without using them, and does not start on a Mac that has neither. The default C compiler and `--cc bundled` are not affected.

**Found:** 2027-01-02, with the repair of [the same for every C compiler](fixed/2027-01-01-a-program-with-any-c-of-its-own-is-linked-with-openssl.md).

## Reproducer

```text
$ yo compile src/digest.yo --cc zig --extern plain.o -o app && otool -L app
```

## Cause

`_openssl_if_used_words` (`src/cli.yo`) asks for the two libraries by an object with `.linker_option` lines. The Mach-O linker of zig 0.16 does not read them: a program that does use
OpenSSL fails there with `undefined symbol: _SSL_CTX_new`. So `-lssl -lcrypto` stay on its command line.

## Fix direction

zig takes `-Wl,-dead_strip_dylibs`, which holds for every library of the line, and `-Wl,-needed_framework,<name>` for a framework that stays; it refuses `-Wl,-needed-l<name>`, so a library that
the program names itself and finds at run time would be lost. Either pass the option only when the program names no library of its own, or wait for a zig that reads `.linker_option`.
