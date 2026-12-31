# A header whose functions only a `Drop` body calls is not included

**Severity:** S2: a valid program does not compile, in every backend.

**Fixed in v0.2.98.**

## Reproducer

```yo
{ println } :: import("std/fmt");
c_include("<ctype.h>", toupper : (fn(c : int) -> int));
Noisy :: struct(n : i32);
impl(
  Noisy,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.n = i32(unsafe(toupper(int(self.n))));
    })
  )
);
main :: (fn() -> unit)({
  a := Box.new(Noisy(n : i32(97)));
  println(`n ${a.*.n}`);
});
export(main);
```

```
a.c:3937:35: error: call to undeclared library function 'toupper' with type 'int (int)'; ISO C99 and later do not support implicit function declarations [-Wimplicit-function-declaration]
```

## Cause

`compile_module` wrote the `#include` lines after the first walk of the program. The synthesis of the destructors comes later, and it is the first that reaches a `Drop` body and what only it calls. A header recorded there was in no `#include`.

On Windows it was hidden: `TempDir`'s `Drop` calls `_rmdir` of `<direct.h>`, and the async runtime includes that header itself, further down. The LLVM printer asks the C compiler about the functions of the program's headers before the runtime is written, so it left the four functions that call `_rmdir` to C.

## Fix

The `#include` lines are written after the synthesis of the destructors. Nothing between the two places writes to that part of the C.

## Test

`tests/c-include-in-drop.test.yo`: it does not compile before the change.
