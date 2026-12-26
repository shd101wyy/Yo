# YIR reads a C constant of a module value out of the compile-time namespace

**Severity:** S3 — no user-visible effect: YIR runs only under `YO_YIR`, and a reader that needs the static's data refuses the body.

**Status:** fixed: `lower_path` asks `_c_member` (`src/evaluator/yir-build/places.yo`), which names the C object. Test: `tests/yir/dump/roots/c-constant.yo`. Found with the survey of statics without data (`static without data: a value that is not known`), 2 bodies in `./src` (`src/manifest.yo:72`, `src/verifier/z3.yo:100`) and 0 in `./std`.

## Reproducer

```yo
fcntl :: import("std/libc/fcntl");
f :: (fn() -> int)(int(fcntl.O_RDONLY));
```

`YO_YIR=dump yo check fixme.yo` prints

```
_1 = use(static source_namespace_…(O_RDONLY: <unknown: i32>, …))
_0 = cast(int-to-int, copy _1.*.f0, int)
```

## Cause

`fcntl.O_RDONLY` is a path. The value of `fcntl` is the module's namespace, which the evaluator knows, so the base of the path is taken as a `::` constant and becomes a static object (`static_place`, `src/evaluator/yir-build/places.yo`). The namespace is a compile-time value that no program holds, and what `O_RDONLY` is comes from the C header.

A C function read the same way is handled (`issues/fixed/2026-12-25-yir-reads-a-c-function-of-a-module-value-out-of-the-compile-time-namespace.md`): `_lower_member` in `build.yo` asks `extern_ref` first. A constant needs the same: a member of a module value that names a C global is that global.
