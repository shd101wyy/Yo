# YIR refuses two uses of a constant that holds the address of another constant

**Severity:** S3 — only behind the `YO_YIR` knob; the body has no lowered form, and the default backend compiles it.

**Found:** 2026-12-26, by the YIR survey over the language tests: `tests/constant-address-store.test.yo` 154:3, 160:44 and 169:3, `tests/ptr-constant-address.test.yo` 63:66 (`static-value`), and `tests/constant-object-identity.test.yo` 95:59 (`place-type`). `YO_YIR=survey yo check` shows both.

## A constant that is a raw pointer

```yo
{ assert } :: import("std/assert");
TARGET :: i32(9);
POINTER :: unsafe(addr_of(TARGET));
store :: (fn() -> unit)({
  unsafe(POINTER.* = i32(8));
});
main :: (fn() -> unit)({
  store();
  assert(unsafe(POINTER.*) == i32(8), "through the pointer");
});
export(main);
```

```text
[yir] fault static-value: body fixme.yo:4:25#182994: a constant holds the address of another, which has no static of the body at fixme.yo:4:25
```

The evaluator's value of the pointer (`PtrVal`) does not say which constant it is the address of, and a copy of the target would be another object. `src/evaluator/yir-build/static-data.yo` refuses it rather than give the body a wrong object.

## A reference field of a constant, as an argument

```yo
{ assert } :: import("std/assert");
A :: i32(7);
Holder :: struct(r : &(i32, static), p : *i32);
HOLDS :: Holder(r : &A, p : unsafe(addr_of(A)));
at :: (fn(x : &(i32, static)) -> *i32)(unsafe(addr_of(x.*)));
main :: (fn() -> unit)({
  assert(unsafe(at(HOLDS.r) == addr_of(A)), "in a struct");
});
export(main);
```

```text
[yir] fault place-type: body fixme.yo:6:24#183054: the place, a local of type `&Holder`, has type `&i32` and the node `i32` at fixme.yo:7:25
```

`HOLDS.r` is an argument at a `&(i32, static)` slot. The lowering has the field's own type, `&i32`, and the node's record has the referent's.

## Fix

Both belong to the constants' data (branch `v0295/const-data`): a constant's address names the constant's own object there.
