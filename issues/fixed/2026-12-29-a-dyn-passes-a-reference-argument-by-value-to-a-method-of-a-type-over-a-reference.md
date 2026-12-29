# A `Dyn` passes a `&T` argument by value to a method of a type that holds a reference: a crash from safe code

**Severity:** S1 — safe code that compiles and reads a wild pointer; with another argument type the C does not compile.

**Found:** 2026-12-29, by an independent test of the borrow checker (the C error); the crash while reducing it. v0.2.95 does both. **Status:** fixed (v0.2.97).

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

## Fix

A `Dyn` method slot takes every `&T` parameter by pointer, except a `&Dyn`, a `&` of a function and a `&unit`, which stay as they were (`dyn_method_slot_is_ptr`, `src/types/utils.yo`). The vtable typedef, the wrapper, the call through the tree emitter, both printers of the lowered body and the argument flags of a suspendable function ask that function. The wrapper converts: it passes `*argN` to a method that takes the value and `argN` to one that takes the pointer (`_wrapper_arg_prefixes`, `src/codegen/functions/dyn.yo`). It casts no function pointer, and a value or a pointer is never cast to the other. A `Dyn(Fn(...))` slot has no `Self` in its signature and did not change.

A method cannot keep a reference in the `Self` behind a `Dyn`, because a `Dyn` is made only of an `Escapable` type (E0909), so no program that keeps one is among the tests.

Test: `tests/dyn-reference-params.test.yo`. Before the fix clang refuses its C. The same programs are clean under clang's AddressSanitizer and UndefinedBehaviorSanitizer with `-fsanitize=function`, and through the lowered body's C printer. The LLVM printer prints the calls through a borrowed `Dyn` and leaves a counted `Dyn` and an argument without bytes to the tree emitter, as before.

## What to write instead on v0.2.96 and earlier

Make the `Dyn` from a type that holds no reference, or take the argument by value.
