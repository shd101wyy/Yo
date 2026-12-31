# Each check of the program has a static record of 64 bytes

**Severity:** S3. Nothing is wrong at run time; a program is larger than it has to be.

**Status:** fixed (v0.2.99). **Found:** 2026-12-31, when the C printed from the lowered bodies became the default. The compiler's own binary (Linux x86-64, clang 21 `-O2`)
is 32.4 MB; made from the C of the tree emitter it is 30.0 MB. A small program does not show it (http-server-demo: 180.4 against 179.8 KB).

## Root cause

A check that fails calls a function that ends the program and says why. `_check_failed_with` (`src/codegen/yir/context.yo`) takes the address of a
static record with the message, the file, the line and the column, so that a check costs its caller one short call. The record is 64 bytes, and in a
position-independent executable each of its two pointers has a relocation of 24 bytes: 112 bytes for each check. The sections of the compiler:

| | Tree emitter | YIR |
| --- | --- | --- |
| `.text` | 26,105,096 | 25,752,488 |
| `.data.rel.ro` | 53,384 | 1,765,064 |
| `.rela.dyn` | 101,184 | 1,394,880 |
| all | 29,959,101 | 32,443,417 |

The records are 3.0 MB more, and the code is 0.35 MB less.

## Repair

There is no record. The report is one string literal, which the call points to, and the position is a second argument, one word:

```c
if (!ok) __yo_ir_check_failed_at("29 25 0 0 std/collections/array-list.yo integer addition overflow", 931u << 12 | 50);
```

`fixed_report` (`src/codegen/yir/values.yo`) says what the numbers are. The checks of one file with one message share their string: the 47,376
checks of the compiler's C have 5,627 reports. The compiler's own binary (Linux x86-64, clang 21 `-O2`, one source):

| | Tree emitter | YIR, records | YIR, strings |
| --- | --- | --- | --- |
| `.text` | 24,977,269 | 24,461,077 | 24,501,493 |
| `.rodata` | 2,572,092 | 2,410,916 | 2,581,860 |
| `.data.rel.ro` | 53,408 | 1,765,216 | 52,128 |
| `.rela.dyn` | 101,184 | 1,394,976 | 100,296 |
| all | 29,377,768 | 33,557,832 | 28,892,424 |

(Measured on the YIR C with its checks rewritten, without the spaces between the parts of a report: at most 12 KB of `.rodata`.)
The C text is 3 % shorter, and `clang -O2` executes 2.9 % fewer instructions for it (2.50 to 2.43 million million; 2.33 for the C of the tree
emitter). `tests/yir/print/values.c` is the golden of both forms.
