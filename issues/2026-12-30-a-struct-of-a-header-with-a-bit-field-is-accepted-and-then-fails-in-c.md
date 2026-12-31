# A header's struct with a bit-field is accepted, and some uses of the field then fail in C

**Severity:** S3 — the program ends with an error of the C compiler in generated code instead of a coded one, or compiles with one C compiler and not with another. No wrong value was found.

**Found:** 2026-12-30, by the audit after [the negation of an unsigned `char`](fixed/2026-12-30-a-lowered-body-negates-an-unsigned-char-without-its-check.md). **Status:** open for the difference between the C compilers. Under `YO_EMIT_VIA=yir` the uses are decided: see "Done".

## Reproducer

`bits.h`:

```c
typedef struct Flags { unsigned int low : 3; unsigned int high : 5; int plain; } Flags;
static inline Flags make_flags(void) { Flags f = { 5, 17, 42 }; return f; }
```

```yo
{ println } :: import("std/fmt");
Flags :: struct(low : uint, high : uint, plain : int);
derive(Flags, Copy, Clone);
c_include("\"bits.h\"", Flags : Type, make_flags : (fn() -> Flags));
seen :: (fn(x : &uint) -> uint)(x.*);
main :: (fn() -> unit)({
  f := unsafe(make_flags());
  println(`${u32(seen(&f.high))}`);
});
export(main);
```

`yo compile lent.yo -I . --cc clang`, on Linux x86-64 at `-O0`:

| The field `high` is | Tree emitter | `YO_EMIT_VIA=yir` |
| --- | --- | --- |
| read by value | `17` | `17` |
| lent with `&` | `17`, from a copy | `error: address of bit-field requested` |
| written (`g.high = uint(9)`) | `error: address of bit-field requested` | written |
| lent with `&mut` and written | `error: address of bit-field requested` | `error: address of bit-field requested` |

With `--cc gcc` each program is refused: E0638, "the field `low` of `Flags` does not match the C struct". The same programs over a struct without bit-fields compile and print the same with both emitters.

## Root cause

The check of a header's declarations (`src/codegen/functions/ffi-checkers.yo`) is C that the C compiler judges. gcc refuses it for a bit-field and clang does not. After it nothing knows that the field is a bit-field, and Yo has no such field: `&f.high` is a reference, which needs an address.

## Done

With the YIR printer, and so for every program once it is the default (`YO_EMIT_VIA=yir`, v0.2.98):

- `&f.high` lent to a call that keeps no reference lends a copy, as the tree emitter does. The builder does this for every integer and `bool` field of a header's struct, since it cannot know which of them are bit-fields.
- `f.high = v` writes the field.
- `&mut f.high`, and a `&f.high` that a result keeps, are E0968. The printer records each such address, and a header checker (`FfiCheckForm.Address`) takes it, so the C compiler decides and the error is at the Yo source.

Test: the CLI case `emit-via-yir-lends-a-bit-field`. The tree emitter keeps the behavior of the table until it is removed.

## Open

gcc refuses the struct as such (E0638) and clang accepts it. Either both refuse it or both accept it.
