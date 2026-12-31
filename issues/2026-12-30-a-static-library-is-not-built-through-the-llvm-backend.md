# A static library is not built through the LLVM backend

**Severity:** S3: `--backend llvm --static-library` is refused with a message (E1509) that names `--backend c`, which builds the library.

**To do before LLVM is the default on a platform** ([LLVM_BACKEND](../plans/backlog/LLVM_BACKEND.md) §7.2): a build step `build.static_library` names no backend, so with another default it would stop building.

## Reproducer

```yo
export(answer);
answer :: (fn() -> i32)(i32(42));
```

```text
$ yo compile lib.yo --backend llvm --static-library -o libanswer.a
error[E1509]: a static library is not built through the LLVM backend yet
help: build the program through C: --backend c
```

`yo build --backend llvm` stops in the same way at a `build.static_library` step, one of a dependency included.

## Cause

An archive is made of one object, compiled from one C file (`_CC_PLAN_STATIC_LIB`, `src/cli.yo`). A build with LLVM IR has at least two units, the IR and the C beside it. That is why `--emit-chunks` does not go with `--static-library` either.

Several objects in one archive are not enough: the units call each other by symbols of external linkage, so two Yo libraries in one program, or a library and the program itself, would define the same functions of std twice.

## Repair

Link the units into one object (`ld -r`, or `clang -r`) and make every symbol local that is no export of the library, before `ar`. `-fvisibility=hidden` does not do that: a hidden symbol still collides in a static link. Not tried: what replaces the second step on Windows (COFF has no hidden symbols, and `lld-link` has no `-r`).
