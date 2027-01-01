# A library of a build file cannot be told to erase its proved checks

**Severity:** S3

**Fixed** (v0.2.99). Test: the library `third` of `tests/cli-cases/build-erases-proved-checks`.

`__yo_build_static_library` and `__yo_build_shared_library` read `proved_checks` as their fifth argument and refuse a
call with more than four:

```yo ignore
__yo_build_static_library("third", "./src/lib.yo", host, "debug", "erase");
```

```
__yo_build_static_library takes at most 4 arguments (name, root, target, optimize), got 5
```

`__yo_build_executable` takes its eighth argument, and `yo build --proved-checks erase` reaches a library too, because it
goes before the build file.

## Root cause

The limit on the number of arguments (`src/evaluator/builtins/build.yo`) was not raised when the argument was added, and
no test gave it to a library.
