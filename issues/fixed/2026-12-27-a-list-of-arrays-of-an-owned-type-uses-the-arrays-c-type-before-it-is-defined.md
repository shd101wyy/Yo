# A list of arrays of an owned type uses the array's C type before it is defined

**Severity:** S2 (a right program does not compile, an error of the C compiler). v0.2.94 has it.

**Status:** fixed (v0.2.96)

```yo ignore
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
H :: struct(f : Array(String, usize(2)));
main :: (fn() -> unit)({
  mut(xs) := ArrayList(Array(String, usize(2))).new();
  xs.push([String.from("a"), String.from("b")]);
  h := H(f : [String.from("a"), String.from("b")]);
});
export(main);
```

```text
error: unknown type name 'Array___yo_t_…_2'
```

`ArrayList(Array(i32, usize(2)))` compiles.

## Where (read in the C, not traced)

The struct of the list holds `Array_<T>_2* _ptr` and is written before the
typedef of `Array_<T>_2`, which waits for its element type `String`. Every other
aggregate behind a pointer has a forward declaration; an array wrapper has none.

Found by the operand grid of the v0.2.95 gate.

## Fix (2026-12-27)

Every array wrapper is forward declared (`typedef struct X_struct X;`) before the first one is defined, and its
definition is `struct X_struct { … };` (`_forward_declare_array_wrappers`, `src/codegen/types/generation.yo`). A
pointer to a wrapper that still waits for its element type is now legal C, as a pointer to any other aggregate is.

Test: `tests/array.test.yo`, "a list of arrays of an owned type".
