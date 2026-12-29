# Reading a compile-time field of a struct through a value is invalid C

**Severity:** S2 — a program that `yo check` accepts fails in the C compiler.

**Status:** open. Found 2026-12-29 with a compiler of `v0297/yir-fallback-kinds`; the default emitter fails in the same way, so develop has it too.

## Reproducer

```yo
{ println } :: import("std/fmt");
Tagged :: struct(a : i32, tag :: "counter", n :: i32(3), b : i32);
main :: (fn() -> unit)({
  s := Tagged(a : runtime(i32(1)), b : i32(2));
  x := s.n;
  println(`${x}`);
});
export(main);
```

```
error: no member named '__yo_v_n' in 'struct __yo_t_14416500748760936427_struct'
```

It is the same for `s.tag`, for `s.n + s.a`, for `(x : i32) = s.k` with `k :: 7`, for a field read through `&s`, and for `Tagged.n` (`error: expected ')'`). Building the struct and reading its other fields is right.

## Cause

The evaluator types the read as a read of a place (`src/evaluator/exprs/property-access.yo`) and gives it no value. The field's value belongs to the type (`TypeField.default_value`, `is_comptime`), and the C struct has no member for it (`get_runtime_struct_fields`).

## Expected

The read has the field's value, known at compile time, and no code reads the struct for it.
