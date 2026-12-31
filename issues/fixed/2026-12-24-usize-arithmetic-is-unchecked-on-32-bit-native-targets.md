# `usize` and `isize` overflow is not checked on the 32-bit x86 and Arm targets

**Severity:** S2 — on `i686-*` and `arm-*` targets `usize` `+ - *` wraps at 32 bits without the abort and
a shift count of 32..63 is undefined behaviour in C.

**Found by:** the fix for
`issues/fixed/2026-12-24-arithmetic-on-the-c-integer-types-is-not-checked.md` (lane v94-c-int-arith,
2026-12-24), reading the width tests of the guards.

## Reproducer

```yo
add :: (fn(a : usize, b : usize) -> usize)(a + b);
main :: (fn() -> unit)({
  _ := add(usize(1), usize(2));
});
export(main);
```

`yo compile <file> --target i686-unknown-linux-gnu --emit-c --skip-c-compiler`: the call of `add` uses
`__yo_add_chk_u64`, whose test is a wrap of 64 bits.

## Cause

`src/codegen/exprs/inline-fns.yo` read `usize` and `isize` as 32 bits only when the target was wasm.

## Fix

`integer_layout` takes their width from the target's pointer size.
