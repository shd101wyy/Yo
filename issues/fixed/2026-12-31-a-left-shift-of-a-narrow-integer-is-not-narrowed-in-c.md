# A left shift of an `i8`, `u8`, `i16` or `u16` keeps the bits that its type does not have

**Severity:** S1 — a wrong result with no error, in the default backend

**Status:** fixed in v0.2.98. Found 2026-12-31 by generated programs (`scripts/backend-programs.py`): 5 of 40 gave one
output through C and another one through LLVM.

C computes `(uint8_t)2 << 7` as the `int` 256. The C that stood for `<<` had no cast back to the operand's type, so the
expression around it saw 256. A shift that is bound to a local first was right, and so was one at compile time. The
printer of C from YIR and the LLVM printer were right.

## Reproduce

```yo
{ println } :: import("std/fmt");
_a :: (fn(x : i8) -> i8)(x);
_u :: (fn(x : u8) -> u8)(x);
_n :: (fn(x : u32) -> u32)(x);
main :: (fn() -> unit)({
  println(usize(_a(i8(127)) << _n(u32(1))));
  println(_u(u8(62)) > (_u(u8(2)) << _n(u32(7))));
  println(i32(_u(u8(255)) << _n(u32(1))));
});
export(main);
```

v0.2.96 prints `254`, `false` and `510`. Right are `18446744073709551614`, `true` and `254`.

## The fix

`_left_shift_expr` (`src/codegen/exprs/inline-fns.yo`) casts the shift of a type narrower than 32 bits back to that type,
as `_unop_narrowed` does for `~` and `-`. `>>` needs none: its result is never wider than its operand.

## The compiler and std

Not hit. Every `<<` in the Yo code of `src/` and `std/` was read. Most have 32 or 64 bits. One of a narrow type is stored
in a value of that type (`std/net/addr.yo`, `std/net/dns.yo`, `std/prelude.yo`'s `checked_shl` and `wrapping_shl`), or its operand is
masked so that the result fits (`std/encoding/{base64,hex,percent}.yo`). So a stage 1 and the portable `yo.c`, which the
printer of an older release writes, are right.

Tests: `tests/narrow-integers.test.yo`, every operator and method on the four types in five uses, and
`tests/int-checked-arithmetic.test.yo`, "a left shift has the width of its operand".
