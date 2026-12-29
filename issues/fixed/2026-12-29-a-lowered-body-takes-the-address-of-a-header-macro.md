# The C of a lowered body that calls a method on a header's macro takes the macro's address

**Severity:** S3 — only under `YO_EMIT_VIA=auto` or `yir`, and in the LLVM backend; the default emitter is right.

**Found:** 2026-12-29, by a run of all test files under `YO_EMIT_VIA=auto` (`tests/s2-triage.test.yo`). **Status:** fixed (v0.2.97).

## Reproducer

With `YO_EMIT_VIA=yir`:

```yo
{ println } :: import("std/fmt");
{ M_PI } :: import("std/libc/math");
main :: (fn() -> unit)({
  println(M_PI.to_string());
});
export(main);
```

```text
error: cannot take the address of an rvalue of type 'double'
    __yo_l2 = ((double*)&M_PI);
```

## Root cause

A name of a `c_include` is a C object to the lowering, and a method's receiver is lent: `ref(&, M_PI)`. A header may define the name as a macro that is a value, which has no address. Nothing in the declaration tells the two apart ([the same fault of the old emitter](c-include-rvalue-macro-constant-cannot-be-addressed.md)).

## Fix

`_lend` (`src/evaluator/yir-build/calls.yo`) lends a copy of a name that a header declares. A program cannot write `&M_PI` itself (it is refused as a compile-time value), so no program holds the address of the object. Test: `tests/cli-cases/emit-via-yir-leaves-no-function` (`header`).
