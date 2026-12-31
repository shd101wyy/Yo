# Unsigned multiplication below 64 bits is not checked

**Severity:** S1 — `u8(200) * u8(2)` is 144 and `u32(100000) * u32(100000)` is 1410065408, silently,
where the manual promises the abort.

**Found by:** the fix for
`issues/fixed/2026-12-24-arithmetic-on-the-c-integer-types-is-not-checked.md` (lane v94-c-int-arith,
2026-12-24), reading the guard the C `uint` type was to share.

## Reproducer

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  a := u8(200);
  b := u8(2);
  println(`u8 ${a * b}`);
  c := u32(100000);
  println(`u32 ${c * c}`);
});
export(main);
```

## Observed

`yo` 0.2.92 and develop, Linux x86-64, rc 0:

```text
u8 144
u32 1410065408
```

## Cause

`__yo_mul_chk_u` (`src/codegen/c/collection.yo`) tested `rr / b != a` on the product computed in
`unsigned long long` and ignored the bound it was given. Operands of at most 32 bits never wrap 64 bits,
so the test never failed: `u8`, `u16`, `u32`, and `usize` where it is 32 bits, since the guards arrived
(#837).

## Fix

The helper tests `rr > hi`. `tests/c-int-arithmetic-abort.test.yo`,
`tests/cli-cases/u32-mul-overflow-panics`.
