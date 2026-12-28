# A newtype of `unit` does not compile on Windows

**Severity:** S2 (the C compiler rejects the layout assertions; MSVC ABI targets)

```yo ignore
_Marker :: newtype(it : unit);
_Held :: struct(mark : _Marker, n : i32);
```

`tests/zero-sized-pointee.test.yo` on `x86_64-pc-windows-msvc` and
`aarch64-pc-windows-msvc`, with `YO_LAYOUT_CHECK=1`:

```
layout: Array___yo_t_…_2 has 4 bytes
size_of(Array___yo_t_…_2) folds to 0
layout: __yo_t_… has 4 bytes
size_of(__yo_t_…) folds to 4
layout: __yo_t_….__yo_v_n is at 0
```

## Root cause

The emitter declares a newtype of `unit` as `typedef struct { uint8_t _zst[0]; }`,
which the MSVC ABI gives 4 bytes. `get_size_of_type` answered the field's size,
0, and the layout engine followed the newtype to `unit`, which is erased.

## Fix

A newtype of `unit` is treated as `Array(T, 0)` is, whose one member also takes
no room: `declared_shape` answers the record with no member, which the layout
gives the target's size of an empty aggregate, and `get_size_of_type` answers 4
on the MSVC ABI.

Test: `tests/zero-sized-pointee.test.yo`, "a newtype of unit is the size an array
of no elements is".
