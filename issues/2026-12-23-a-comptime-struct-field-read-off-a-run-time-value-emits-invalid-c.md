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

The C struct has no member for a `comptime` field. Where `h` has other run-time fields, `h.n` is not folded to the
field's value and codegen emits a member access. The value belongs to one value of `H`, not to the type, so a run-time
`h` has nowhere to keep it: either the read folds while `h`'s construction is known, or it is an error that says so.
