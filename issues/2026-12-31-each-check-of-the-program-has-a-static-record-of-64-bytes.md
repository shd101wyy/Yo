# Each check of the program has a static record of 64 bytes

**Severity:** S3. Nothing is wrong at run time; a program is larger than it has to be.

**Found:** 2026-12-31, when the C printed from the lowered bodies became the default. The compiler's own binary (Linux x86-64, clang 21 `-O2`)
is 34.8 MB; made from the C of the tree emitter it is 27.5 MB. A small program does not show it (http-server-demo: 180.4 against 179.8 KB).

## Root cause

A check that fails calls a function that ends the program and says why. `_check_failed_with` (`src/codegen/yir/context.yo`) takes the address of a
static record with the message, the file, the line and the column, so that a check costs its caller one short call. The record is 64 bytes, and in a
position-independent executable each of its two pointers has a relocation of 24 bytes: 112 bytes for each check. markdown-yo:

| `clang -O2 -c` | Tree emitter | YIR |
| --- | --- | --- |
| `.text` | 791,734 | 777,871 |
| `.data.rel.ro` | 0 | 102,336 (1,599 records) |

The compiler has 46,236 records: 5.2 MB of the 7.3 MB. The rest is not measured.

## Repair

The records differ in the line and the column; the message and the file are a few hundred pairs. One record for each pair, and the line and the
column as two more arguments of the call: about 10 bytes of code instead of 112.
