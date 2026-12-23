# An argument of a `Dyn` method call is not checked against a `static` parameter

**Severity:** S1: safe code that `yo check` accepts reads freed memory (heap-use-after-free).

**Found:** 2026-12-23, by lane `array-origins`, while probing generic instances at `Dyn` types. v0.2.92 and develop `678e72ef6b` accept it.

## Reproducer

```yo
{ String } :: import("std/string");
{ System } :: import("std/heap/system");
global_allocator :: System;
P :: trait(get : (fn(self : &Self, x : &(str, static)) -> Option(&(str, static))));
Z :: struct(n : i32);
impl(Z, P(get : (fn(self : &Self, x : &(str, static)) -> Option(&(str, static)))(.Some(x))));
main :: (fn() -> unit)({
  (mut(h) : Option(&(str, static))) = .None;
  {
    s := String.from("abcdefghijklmnopqrstuvwxyz0123456789");
    v := s.as_str();
    (d : Box(Dyn(P))) = dyn(Box.new(Z(n : i32(1))));
    h = d.*.get(v);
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

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run: `AddressSanitizer: heap-use-after-free`. A trait with a type argument, `Dyn(Get(&(str, static)))`, behaves alike.

Refused as they should be, E0923: the same call on `Z` itself, on a `d : &D` with `D <: P`, and a `static` parameter of a `Dyn(Fn(…))`, an `Impl(Fn(…))` or a function pointer.

## Root cause

Not traced. The `static` check of an argument runs on the call routes above; the route of a `Dyn` member call does not reach it.
