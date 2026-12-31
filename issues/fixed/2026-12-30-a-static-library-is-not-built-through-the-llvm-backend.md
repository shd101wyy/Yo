# A static library is not built through the LLVM backend

**Severity:** S3: `--backend llvm --static-library` is refused with a message (E1509) that names `--backend c`, which builds the library.

**Fixed in v0.2.99.**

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

## Fix

The archive has one object for the C and one for the IR, and every name that is no export gets an ending that is the library's own (`library_names`, `src/codegen/chunk-assembly.yo`): the hash of its export names, since two libraries in one program have no export in common. The IR has the new names, and the C has a `#define` for each. So no tool has to make a symbol local, on any platform. The names in a single C file stay `static`, and that route is as before.

`-flto=thin` is left out: the linker of the program may read no bitcode.

## Test

`tests/cli-cases/backend-llvm-links-two-yo-libraries`: two libraries and the program have the same functions of std. `tests/internal/chunk-assembly.test.yo`, "a library gives each name that only its units share one of its own".
