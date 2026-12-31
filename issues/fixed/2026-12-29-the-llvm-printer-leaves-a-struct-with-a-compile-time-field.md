# The LLVM printer leaves a function that builds a struct with a compile-time field

**Severity:** S3 — the program is right, because the C printer writes the function; `YO_BACKEND=llvm`, which has no other printer, refuses it.

**Status:** fixed in v0.2.97 (#2932): `_aggregate` and `_parts` pass over the field (`is_compile_time_field` in `src/codegen/llvm/places.yo`). Found 2026-12-29 with the compiler of `v0297/yir-kinds-on-f5`, which did not have that yet. Test: the CLI case `backend-llvm-leaves-no-function`.

## Reproducer

```yo
Tagged :: struct(a : i32, header :: 1, b : i32);
tagged :: (fn(a : i32) -> i32)({
  value := Tagged(a : i32(3), b : a);
  value.a + value.b
});
main :: (fn() -> unit)({
  _sum := tagged(runtime(i32(5)));
});
export(main);
```

`YO_BACKEND=auto YO_EMIT_REPORT=1 yo compile`:

```
[emit] llvm: left layout: the field header of Tagged has no storage
```

## Cause

`_aggregate` (`src/codegen/llvm/ops.yo`) asks for the offset of every field, and `_parts` (`src/codegen/llvm/data.yo`) does the same for a known value. The C printer passes over the field: `is_compile_time_field` (`src/codegen/yir/constants.yo`).

## Expected

Both pass over a field for which that function holds. The test is a struct with such a field in `tests/llvm`.
