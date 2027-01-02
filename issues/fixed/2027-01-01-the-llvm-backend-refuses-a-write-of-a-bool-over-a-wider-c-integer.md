# The LLVM backend refuses a write of a `bool` field over a wider C integer

**Severity:** S3: the program is refused with the reason, and `--backend c` builds it.

- Filed: 2027-01-01, found while the values of a header's fields were repaired.
- Status: fixed in v0.2.100; before it, the LLVM backend refused each program with such a struct.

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

## Fix

`wide_bool` (`src/codegen/llvm/places.yo`) says that a place ends at such a field and how many bytes C has for it, and `store_wide_bool` writes 1 or 0 in all of them, as C does. An address of the field (`flip(&mut f.on)`) was refused in the same words; now the C unit's check of it ends the build with E0968, as through `--backend c`.

Test: `tests/cli-cases/a-value-of-a-header-has-its-yo-type`.
