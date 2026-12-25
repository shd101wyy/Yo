# `p.add(n)` on a `*unit` moves `n` bytes, and `size_of(unit)` is 0

**Severity:** S3 — the C backend gives the operation the meaning a GNU extension of C has for `void*`; the lowered
form says "the count times the pointee's size", which is 0. No program of the tree depends on either.

**Found by:** lane `ll-body` of the LLVM backend (2026-12-25), comparing the comment of `PrimOp.PtrAdd`
(`src/yir/body.yo`) with the C emitter.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(x) := i32(5);
  p := (*unit)(unsafe(addr_of(x)));
  q := unsafe(p.add(usize(3)));
  println(`moved ${unsafe((*u8)(q).offset_from((*u8)(p)))} size ${size_of(unit)}`);
});
export(main);
```

## Observed

`yo compile`, Linux x86-64, a develop build (0.2.94-dev):

```text
moved 3 size 0
```

## Cause

`*unit` is `void*` in C, and `p + n` on a `void*` is the extension gcc and clang share: an element of one byte. The
LLVM printer moves the address by `n * 0`. `offset_from` has the same split: C divides by 1, and the LLVM printer
leaves the body to the C printer, because a division by 0 has no meaning.

## Fix

By the comment of `PrimOp.PtrAdd` the pointer moves by 0, and one byte is a meaning the C compiler chose, which
LOWERED_IR §16 A4 allows no operator. Whether the language should allow the operation at all on a pointee without a
size is open; `offset_from` has no answer there. Refusing `add`, `sub` and `offset_from` at compile time ends both.
