# A `comptime` struct field read off a run-time value emits invalid C

**Severity:** S2: a program that `yo check` accepts does not compile.

Found 2026-12-23 by lane v93-self-in-field-default.

## Reproducer

```yo
{ println } :: import("std/fmt");
H :: struct(x : u64, comptime(n) : usize);
main :: (fn() -> unit)({
  h := H(x : u64(1), n : usize(3));
  println(`${h.n}`);
});
export(main);
```

```
error: no member named '__yo_v_n' in 'struct __yo_t_4846736057518345454_struct'
```

The same with a default, `(comptime(n) : usize) ?= usize(3)`, and the field left out. A program that never reads `h.n`
compiles.

## Root cause

The field's value belongs to one value of `H`, and a value in the running program has no storage for it. The read had no value and no
diagnostic.

## Fix

E1101 at the read. A value that is known while compiling (`h :: H(...)`) still gives the field.

## Test

`tests/comptime-slots.test.yo`.
