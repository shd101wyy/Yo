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

## Root cause

Not traced. The origin computation knows what the result holds (the E0911 above). The `static` check (`_static_value_offense`, `src/evaluator/utils.yo`) reads the value's type and roots by its own walk, `_static_value_roots`, and finds neither for this call.
