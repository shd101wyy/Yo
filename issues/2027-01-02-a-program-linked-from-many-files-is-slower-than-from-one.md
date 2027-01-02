# A program linked from many files is slower than from one

**Severity:** S3

`yo check tests/option-result-combinators.test.yo`, user seconds, best of five in turn on one machine, by three builds of one source of
the compiler with `--optimize 2`:

| The compiler's own build | Seconds |
| --- | --- |
| C in one file | 8.6 |
| C in 29 files, ThinLTO (`--emit-chunks 29`) | 10.3 |
| LLVM IR in 29 files and the C half, ThinLTO (`--backend llvm`, its own choice for 290 MB of IR) | 10.4 |

So the backend does not cost it; the splitting does. ThinLTO imports the functions that another file calls, but it does not optimize the
program as one: a function's only caller is often in another file, and then it is not private. `-inline-threshold=325` makes up for part of
it (`plans/backlog/COMPILE_TIME.md` §7.3, where 512 units cost 3.8%).

The one-file build used clang 21 and the two others the bundled clang 22, so the real difference may be smaller. The first step is the
one-file build with the bundled clang.

It matters for programs above 8 MB of IR (`_MIN_UNIT_BYTES` in `src/codegen/llvm/units.yo`), which the LLVM backend splits when nobody
asks for a number. `--emit-chunks 1` keeps one file and takes longer to build.

**To try:** files by who calls whom instead of by module, so that a function and its only caller share one; a higher import limit
(`-import-instr-limit`) for a build that ships.
