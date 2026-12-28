# A `Dyn` passes a `&T` argument by value to a method of a type that holds a reference: a crash from safe code

**Severity:** S1 — safe code that compiles and reads a wild pointer; with another argument type the C does not compile.

**Found:** 2026-12-29, by an independent test of the borrow checker (the C error); the crash while reducing it. v0.2.95 does both. **Status:** OPEN.

## Reproducer

```yo
{ assert } :: import("std/assert");
G :: (fn(comptime(T) : Type) -> comptime(Type))(struct(n : i32));
Sink :: trait(put : (fn(self : &Self, v : &Rc(i32)) -> i32));
impl(G(&i32), Sink(put : (fn(self : &Self, v : &Rc(i32)) -> i32)(v.*.*)));
feed :: (fn(d : &Dyn(Sink), v : &Rc(i32)) -> i32)(d.put(v));
main :: (fn() -> unit)({
  g := G(&i32)(n : i32(1));
  b := Rc.new(i32(41));
  assert(feed(dyn(&g), &b) == i32(41), "through the Dyn");
});
export(main);
```

The program compiles and dies with SIGSEGV. The direct call `g.put(&b)` is right, and so is the same `Dyn` over a type that holds no reference.

With `&String` in place of `&Rc(i32)` the C compiler refuses it:

```text
error: operand of type '__yo_t_…' (aka 'struct __yo_t_…') where arithmetic or pointer type is required
  return __yo_fs_…(((__yo_t_…*)self_ptr), (__yo_t_… const *)arg1);
```

A generic impl reaches it too: `impl(generic(T : Type), K(T), Sink(T)(put : (fn(self : &Self, v : T) -> i32)(…)))` with `T = &String`.

## Root cause

Whether a `&T` parameter is passed as a pointer is read off the whole signature (`fn_param_is_ptr_borrow`, `src/types/utils.yo:6842`): it is when another parameter could keep a reference. A method whose `Self` holds a reference answers yes. The vtable slot's signature has no `Self` to read, so it passes the value. The wrapper then casts the value to the method's pointer type (`arg_casts`, `src/codegen/functions/dyn.yo:887`), where C accepts it whenever the value is itself pointer-sized.

## Plan

1. A `Dyn` method slot takes every `&T` parameter as a pointer (a `&Dyn` and a `&` of a function stay as they are). `Self` is erased there, a hidden type may hold a reference, and such a type's method takes every `&T` by pointer. One function says so, `dyn_method_slot_is_ptr` (`src/types/utils.yo`), beside `fn_abi_param_is_ptr`. A `Dyn(Fn(...))` slot has no `Self` in its signature and does not change.
2. Every side of a slot asks that function: the vtable typedef (`src/codegen/types/generation.yo`), the wrapper's signature (`src/codegen/functions/dyn.yo`), the call through the tree emitter (`dyn_vtable_slot_param_is_ref`), the call through the lowered body's C printer (`src/codegen/yir/calls.yo`) and through the LLVM printer (`src/codegen/llvm/boundary.yo`), and the argument flags of a suspendable function (`src/codegen/async/state-machine.yo`).
3. The wrapper converts: where the method takes the value, it passes `*argN`; where it takes the pointer, `argN`. It never takes the address of its own copy, which a method that keeps the reference would outlive, and it casts no function pointer.
4. Tests: the two programs above, a method that keeps the reference, a `Box(Dyn)` and an `Rc(Dyn)` receiver, a generic trait at `T := &String`; run under ASan and UBSan with `-fsanitize=function` under clang, and through the lowered body's C printer and the LLVM printer.

## What to write instead

Make the `Dyn` from a type that holds no reference, or take the argument by value.
