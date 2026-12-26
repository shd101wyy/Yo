# `p.add(n)` on a `*unit` moves `n` bytes, and `size_of(unit)` is 0

**Severity:** S3 — the C backend gives the operation the meaning a GNU extension of C has for `void*`; the lowered
form says "the count times the pointee's size", which is 0. No program of the tree depends on either.

**Status:** fixed.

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

`*unit` is `void*` in C, and `p + n` on a `void*` is the extension gcc and clang share: an element of one byte.
`offset_from` had the same split: C divides by 1 for a `void*`, and by 0 for a pointer to an `Array(T, 0)`.

Two neighbours came out of the same lowering:

- `*void` and a pointer to an opaque extern type got a byte, or whatever size C has for the type, per element, though
  Yo knows no size for either.
- A pointer to an unsized type (`*[i32]`) passed `yo check` and failed in the C compiler: `invalid operands to binary
  expression ('__yo_slice_t' and 'unsigned long long')`.

## Decision

`p.add(n)` and `p.sub(n)` move by `n * size_of(T)` bytes, so by 0 over a type of size 0, with `n` still evaluated. A
distance over a type of size 0 is a division by 0 and panics. A pointee with no size is E0639 for all three. `*unit` is
not refused: `HashSet(T)` is `HashMap(T, unit)`. Registry: `YO_DESIGN.pointer-arithmetic-size`.

A search of `std` and `src` found no arithmetic on `*void`, on an opaque pointee or on an unsized one.

## Fix

- `_refuse_unmeasured_pointee` (`src/evaluator/calls/function.yo`) raises E0639 where a raw pointer's `add`, `sub` or
  `offset_from`, or the builtin under it, is called with a pointee that has no size.
- `_ptr_offset` and `_ptr_distance` (`src/codegen/exprs/inline-fns.yo`) emit the pointer, or the panic, for a pointee of
  size 0. The lowered form (`src/evaluator/yir-build/builtins.yo`) puts a failing `check` before such a `ptr-diff`.

Tests: `tests/zero-sized-pointee.test.yo`, `tests/cli-cases/pointer-arithmetic-without-a-size-is-e0639`,
`tests/cli-cases/a-pointer-distance-over-a-zero-sized-type-panics`, `tests/internal/yir-build-builtins.test.yo`.
