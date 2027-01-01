# An array field of a `c_include`-adopted struct cannot be read: the emitted C indexes the header's array as a Yo array struct

**Severity:** S2 — a program that reads an array field of a C struct it adopts (raylib's `VrStereoConfig.projection`, `Shader.locs`-style buffers, any `char name[32]`) fails the C compile with an error about generated C, so the binding cannot be used for that field at all.

- Filed: 2026-12-18 by the v0.2.92 header-checker census (VERDICTS-121 Q4, `plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §5.5): raylib-yo adopts nine structs with 14 array fields, and every one of their checkers was refused.
- Status: open. Reproduced on `yo 0.2.89` (a stage 1 of `integ/v0291` at `4674428bd1`) with this tree's `std`.
- 2027-01-01: the LLVM backend, the default on Linux and macOS, reads and writes such a field. The C backend still fails as below.

## Reproducer

`tmp/arr/pair.h`:

```c
typedef struct Pair { float v[2]; int n; } Pair;
static inline Pair pair_make(float a, float b) { Pair p = { { a, b }, 2 }; return p; }
```

`tmp/arr/main.yo`:

```yo ignore
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
Pair :: struct(v : Array(f32, 2), n : i32);
c_include("\"pair.h\"", Pair : Type, pair_make : (fn(a : f32, b : f32) -> Pair));
main :: (fn() -> unit)({
  p := unsafe(pair_make(f32(1.5), f32(2.5)));
  x := p.v(usize(1));
  println(&x);
});
export(main);
```

`yo compile main.yo --std-path ../../std -I . -o a.out`:

```text
a.out.c:2528:62: error: member reference base type 'float[2]' is not a structure or union
8 warnings and 1 error generated.
yo: error: compile: C compiler failed (exit 1) on a.out.c
```

## Root cause

An adopted struct is laid out by its header (`get_adopted_extern_c_type`, `src/codegen/types/collection.yo`), so its field `v` is the C array `float v[2]`. Codegen still lowers every read of an `Array(T, N)` value as Yo's array struct (`Array_float_2`, whose elements are a member), so the index becomes a member access on `p.v`, which C refuses. The same holds for a copy of the field (`Array_float_2 a = p.v;`: "initializing 'Array_…' with an expression of incompatible type 'float[2]'", as the census checkers show).

## Fix direction

Inside an adopted struct an `Array(T, N)` field is the header's `T[N]`: an index reads `p.v[i]` directly, a copy of the whole field goes through `memcpy` into the Yo array struct (and back for a write). The v0.2.93 header checker needs the matching shape for such a field (an element pointer, `T* r = p->v;`, plus a size check), since a C array is neither assignable nor an initializer.

## Test

Lands with the fix: a case beside `tests/c-include-struct-by-value.test.yo` whose header struct has an array field, reading one element and copying the whole field.
