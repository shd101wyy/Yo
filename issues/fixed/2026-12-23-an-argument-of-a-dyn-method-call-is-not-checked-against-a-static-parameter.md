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

## Other forms of the same cause

Each is accepted by v0.2.92 and by develop `678e72ef6b`, and refused with a method called on the value itself:

- The same `Dyn` behind `&Dyn(P)`, `Rc(Dyn(P))`, `Dyn(P, Q)` and a struct's field; a `self : &mut Self` member that keeps the argument; a default member; a parameter list with others before the `static` one. All E0923 now. Under ASan the first and the keeping member are heap-use-after-free.
- A `&mut` out-parameter over one origin with the argument (`put(self, x : &(str, p), out : &mut Option(&(str, p)))`): the callee may store `x` through `out`, and the caller's holder kept no loan (heap-use-after-free). Now E0911, or E0923 where the holder is spelled over `static`.
- One place lent twice: `d.*.two(xs, xs)` into `(a : &T, b : &mut T)` (heap-use-after-free), `d.*.grow(d.*.peek())` with `grow(self : &mut Self, r : &i32)`, and `show(d.*.peek(), d.*.add())`. Now E0910.

## Root cause

`_lend_through_args`, `_lend_through_fn_type`, `_call_lends` and `_written_argument_slots` (`src/evaluator/calls/function.yo`) read a method's parameter slots off its function VALUE (`lookup_method_callee_value`). A member called through `Dyn` has none: its vtable slot is known by type, which the dispatch records under the call's id (`record_method_callee_type`). So the call had no slots, `lend_through` returned at its first line, and the receiver and the borrows passed bare were no lends.

## Fix

`method_call_fn_type` (`src/evaluator/utils.yo`) answers a method call's function type from the value or, without one, from the recorded type; the sites above and the two that ask whether a method takes `self : &mut Self` read it.

A `Dyn` receiver is a lend now, so the `mut` rule (E0917) sees it too. A local that holds a `&mut Dyn(P)`, `(e : &mut Dyn(P)) = dyn(&mut m)`, needs no `mut` for `e.bump()`: the call writes `m` (`place_require_mut`).

## Test

`tests/origins/unsound/dyn-method-*.yo`.
