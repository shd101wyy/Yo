# The LLVM backend refuses a write of a `bool` field over a wider C integer

**Severity:** S3: the program is refused with the reason, and `--backend c` builds it.

- Filed: 2027-01-01, found while the values of a header's fields were repaired.
- Status: open. v0.2.100; before it, the LLVM backend refused each program with such a struct.

`flag.h` is `typedef struct { int on; int n; } Flag;`.

```yo
{ println } :: import("std/fmt");
Flag :: struct(on : bool, n : i32);
c_include("\"flag.h\"", Flag : Type);
main :: (fn() -> unit)({
  mut(f) := Flag(on : false, n : i32(1));
  f.on = true;
  on := f.on;
  println(&on);
});
export(main);
```

```text
error[E1510]: the LLVM backend cannot compile this function yet: layout: a write of on, a bool that C has in 4 bytes
```

## Workaround

Build the value again, `Flag(on : true, n : f.n)`, or use `--backend c`.

## Root cause

`_step` (`src/codegen/llvm/places.yo`) gives the address of the field, and the store at it writes the one byte of a `bool`. That would leave the other bytes of the `int` as they were.

## Fix direction

The place says how wide C has the field, and a store of a `bool` there writes an integer of that width.
