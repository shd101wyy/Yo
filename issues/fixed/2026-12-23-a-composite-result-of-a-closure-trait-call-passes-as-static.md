# A composite result of a `Dyn(Fn(…))` or `Impl(Fn(…))` call passes as `static`

**Severity:** S1: safe code that `yo check` accepts reads freed memory (heap-use-after-free).

**Found:** 2026-12-23, by lane `array-origins`, while probing generic instances at `Dyn` types. v0.2.92 and develop `678e72ef6b` accept it.

## Reproducer

```yo
{ String } :: import("std/string");
{ System } :: import("std/heap/system");
global_allocator :: System;
main :: (fn() -> unit)({
  (mut(h) : Option(&(str, static))) = .None;
  {
    s := String.from("abcdefghijklmnopqrstuvwxyz0123456789");
    v := s.as_str();
    (d : Box(Dyn(Fn(x : &str) -> Option(&str)))) = dyn(Box.new((x : &str) => Option(&str).Some(x)));
    h = d(v);
  };
  match(
    h,
    .Some(r) => if(r != "abcdefghijklmnopqrstuvwxyz0123456789", {
      __yo_panic("dead");
    }),
    .None => __yo_panic("none")
  );
});
export(main);
```

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run: `AddressSanitizer: heap-use-after-free`.

The same with the call in a function that returns it, `_grab :: (fn(f : &Impl(Fn(x : &str) -> Option(&str)), s : &str) -> Option(&(str, static)))(f(s))`, and with `f : &Box(Dyn(Fn(…)))`.

Refused as they should be, E0923: a named function and a function pointer in place of the closure, and a store of the result through an `out : &mut Option(&(str, static))`. With `h : Option(&str)` the program above is E0911, so only the `static` check misses what the result holds.

Accepted as well, all E0923 now: a closure bound to a local `Impl(Fn(…))`, `FnMut` and `FnOnce` in either form, `d.*(v)` on a `Box` or an `Rc`, a closure in a struct's field, a tuple result, and the result written into a struct literal, a field, a `cond` arm, a list's element or an argument.

## Root cause

`_origin_of_into` (`src/evaluator/utils.yo`) skips a node whose type carries no origin. A call typed at a slot over `static` is typed as the slot, so it asks the callee's declared result instead (`projection_call_callee_type`), and that answers a closure-typed callee only when its result IS a reference. For `Option(&str)` or a tuple it said nothing, the call was read as holding no place, and no place is `static`. With `h : Option(&str)` the node's own type carries the origin and the skip does not apply, hence the E0911.

## Fix

The skip asks `_call_binding_func_type`, which answers every closure-typed callee. The value then holds what its arguments hold, as it does at any other slot.

It is a wall: a closure's result over one named parameter (`Fn(x : &str, y : &str) -> Option(&(str, x))`) is still read as holding every argument, so `f("literal", v)` stored as `static` is refused though it is sound. At a slot that is not `static` the same call already froze both.

## Test

`tests/origins/unsound/closure-call-static-*.yo`.
