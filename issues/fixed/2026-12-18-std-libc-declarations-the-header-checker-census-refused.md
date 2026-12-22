# std/libc declarations that change a value or do not name the header's type

**Severity:** S3 — no std module calls them today, but a program that reads `UCHAR_MAX` gets -1, one that calls `ftell` on a file past 2 GiB gets a truncated offset, and one that calls `localtime`, `mktime`, `strftime`, `asctime`, `gmtime`, `timespec_get` or `readdir` through `std/libc` does not compile.

- Filed: 2026-12-18 by the v0.2.92 header-checker census (VERDICTS-121 Q4, `plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §5.5), which checked every `std/libc` declaration against its header on ten target configurations.
- Status: fixed in the same branch (`v0292/v121`).

## Findings and fixes

| Declaration | Header | Census verdict | Fix |
| --- | --- | --- | --- |
| `UCHAR_MAX : char` (`std/libc/limits.yo`) | `int`, 255 | "conversion from 'int' to 'char' changes value from 255 to -1", every target but arm64 | `int`, with `SCHAR_MIN`, `SCHAR_MAX`, `CHAR_MIN`, `CHAR_MAX` (all `int` in C; `SCHAR_MIN` was refused on arm64, where `char` is unsigned) |
| `MB_CUR_MAX : int` (`stdlib.yo`) | `size_t` | "conversion from 'size_t' to 'int' may change value", every 64-bit target | `usize` |
| `ftell : (fn(stream : *FILE) -> int)` (`stdio.yo`) | `long` | "conversion from 'long int' to 'int' may change value", every LP64 target | `-> long` |
| `tm : Type`, `timespec : Type` (`time.yo`), `dirent : Type` (`dirent.yo`) | `struct tm`, `struct timespec`, `struct dirent` (no typedef) | "must use 'struct' tag to refer to type 'tm'", in the checkers and in the type declarations every use emits | `c_type("struct tm")` and the two others |

Reproducer for the value: `{ UCHAR_MAX } :: import("std/libc/limits"); assert(UCHAR_MAX == int(255));` failed (the C is `char r = UCHAR_MAX;`, -1 where `char` is signed). For the spelling: any call of `localtime` through `std/libc/time` emitted `typedef tm* …`, refused by every C compiler.

## Root cause

The declarations were written from memory of the C names, and nothing compared them with the header: C converts an arithmetic value silently, and an opaque `Name : Type` lowers to the bare name, which only a typedef'd struct has.

## Test

`tests/c-include-c-type.test.yo`, "std/libc limits keep their values and struct tm is spelled with its tag": reads `UCHAR_MAX` and `SCHAR_MIN` and calls `localtime`. It fails before the fix (the value and the batch's C compile) and passes after.

The census's other findings (declarations of functions a platform does not have, the `const`-qualified comparator of `qsort`/`bsearch`, platform-dependent signedness) are recorded in `MOJO_ADOPTION_CANDIDATES.md` §5.5, not here.
