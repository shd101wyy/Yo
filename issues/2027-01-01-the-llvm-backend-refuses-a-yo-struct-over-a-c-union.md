# The LLVM backend refuses a Yo struct that adopts a C `union`

**Severity:** S3: the program is refused with a coded error that names the C backend, which compiles it.

- Filed: 2027-01-01, met while the derived traits of a header's type were tried on both backends.
- Status: open. The same before and after that repair.

## Reproducer

`fields.h`:

```c
#include <stdint.h>
typedef union { uint32_t x; uint32_t y; } Both;
```

```yo
{ println } :: import("std/fmt");
Both :: struct(x : u32, y : u32);
c_include("\"fields.h\"", Both : Type);
derive(Both, Copy, Clone);
main :: (fn() -> unit)({
  a := Both(x : u32(1), y : u32(2));
  b := a.clone();
  n := b.y;
  println(&n);
});
export(main);
```

`yo compile both.yo -I . --backend llvm --cc clang`:

```text
error[E1510]: the LLVM backend cannot compile this function yet: layout: Both is laid out by "fields.h"
```

With `--backend c` it prints 2.

The same program over `typedef struct { uint32_t x; uint32_t y; } Both;` prints 2 on both.

## Root cause

The probe of the headers gives the offset and the size of each field. `_padded`
(`src/codegen/llvm/probe.yo`) makes a record of them in the order of their offsets
and refuses two fields that share bytes ("two fields of Both share their bytes").
The type then has no shape. The error says only that, and not the reason.

## Fix direction

Lay such a type out as an overlay, as a Yo `union` is, when two fields share bytes.
Until then, register the reason as the shape (`TypeShape.Unknown(why : …)`), as it
is done for a type that the C compiler refuses, so that the error names it.
