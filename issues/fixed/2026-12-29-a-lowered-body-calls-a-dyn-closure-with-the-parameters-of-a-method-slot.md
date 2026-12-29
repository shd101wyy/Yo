# The C of a lowered body that calls a `Dyn(Fn(x : &T))` does not compile

**Severity:** S3 — only under `YO_EMIT_VIA=auto` or `yir`, and in the LLVM backend; the default emitter is right.

**Found:** 2026-12-29, by a run of all test files under `YO_EMIT_VIA=auto`: `tests/dyn.test.yo` and `tests/generic-callback-reference-param.test.yo`. No release has it. **Status:** fixed (v0.2.97).

## Reproducer

With `YO_EMIT_VIA=yir`:

```yo
{ assert } :: import("std/assert");
Rank :: struct(n : i32);
ask :: (fn(f : &Dyn(Fn(r : &Rank) -> i32), r : &Rank) -> i32)(f(r));
size :: (fn(r : &Rank) -> i32)(r.n * i32(10));
main :: (fn() -> unit)({
  b := Rank(n : i32(2));
  by_name := size;
  assert(ask(dyn(&by_name), &b) == i32(20), "through the Dyn");
});
export(main);
```

```text
error: passing '__yo_t_… *' to parameter of incompatible type '__yo_t_…'; dereference with *
  __yo_l0 = __yo_l3.vtable->call(__yo_l3.data, ((__yo_t_…*)__yo_l4));
```

With a parameter of type `&i32` clang gives a conversion error, and with a pointer-sized `T` the call would read a wrong value.

## Root cause

[A `Dyn` method slot takes every `&T` by pointer](2026-12-29-a-dyn-passes-a-reference-argument-by-value-to-a-method-of-a-type-over-a-reference.md) since v0.2.97 (`dyn_method_slot_is_ptr`); the slot of a closure trait's `call` did not change. The lowering records a call `f(r)` of a `&Dyn(Fn(...))` as the member `call`. `_dyn` (`src/codegen/yir/calls.yo`, `src/codegen/llvm/calls.yo`) gave every member the parameters of a method slot.

## Fix

`_dyn` gives the `call` of a closure trait `c_params`, and any other member `c_slot_params`. Test: `tests/cli-cases/emit-via-yir-leaves-no-function` (`dyn call`).
