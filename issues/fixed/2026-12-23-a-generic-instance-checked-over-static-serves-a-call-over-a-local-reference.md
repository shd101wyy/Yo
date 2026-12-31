# A generic instance checked over `static` serves a call over a local's reference

**Severity:** S1: safe code that `yo check` accepts reads freed memory (heap-use-after-free).

**Found:** 2026-12-23, by lane `array-origins`, while probing how a generic body is judged on `v0293/static-in-holder`. v0.2.92 accepts it.

**Fixed:** 2026-12-23.

## Reproducer

```yo
{ String } :: import("std/string");
{ System } :: import("std/heap/system");
global_allocator :: System;
_mk :: (fn(generic(T : Type, p : Origin), x : &(T, p), n : i32) -> Tuple(&(str, static), i32))((x.*, n));
main :: (fn() -> unit)({
  (g : &(str, static)) = "abc";
  a := _mk(&g, i32(1));
  if(a.1 != i32(1), {
    __yo_panic("n");
  });
  (mut(h) : Tuple(&(str, static), i32)) = ("zzz", i32(0));
  {
    s := String.from("abcdefghijklmnopqrstuvwxyz0123456789");
    v := s.as_str();
    h = _mk(&v, i32(1));
  };
  if(h.0 != "abcdefghijklmnopqrstuvwxyz0123456789", {
    __yo_panic("dead");
  });
});
export(main);
```

`yo check` exits 0. Compiled with `--optimize 0 --sanitize address` and run: `AddressSanitizer: heap-use-after-free`.

Without the first call, `_mk(&g, …)`, the same program is E0923. A `static` on a local of the body, and a method of `W(&(str, static))` followed by the same method of `W(&str)`, behave alike.

## Root cause

A generic body is evaluated and checked once per instance. The cache that finds an instance again (`_find_specialization_cache`, `src/evaluator/calls/helper.yo`) compares types with origins erased, and so does the instance's id. `&(str, static)` and `&(str, v)` were therefore one instance, checked at whichever call came first. `static` is the one origin the body can rely on: at `T := &(str, static)` the body above is right, at `T := &(str, v)` it is not.

The memo of type constructors had the same gap (`issues/fixed/2026-12-22-an-origin-constructor-that-returns-no-type-of-its-own-keeps-its-parameters-name.md`).

## Fix

The positions at which an instance's type arguments and parameter types spell `static` are a part of its cache key, of its id and of the recursion guard (`_static_instance_key`, `_static_positions_into`). Instances that differ in other origins are still shared: a body cannot name those. The origin of a reference parameter itself is the signature's and does not count. The walk reads every type an origin can stand in, function types, `Dyn` members, futures and `Item := …` bounds included, and has no depth at which it gives up.

Rows: `tests/origins/unsound/static-instance-*.yo`.
