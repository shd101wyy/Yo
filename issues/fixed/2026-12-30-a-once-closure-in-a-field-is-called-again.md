# An `FnOnce` closure in a field can be called, and called again: a double free

**Severity:** S1 (memory safety): a program without `unsafe` that both borrow checkers accept frees twice.

**Status:** fixed in v0.2.97.

Found 2026-12-30 with the check of the v0.2.97 notes. v0.2.96 has it too.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
W :: (fn(comptime(F) : Type) -> comptime(Type))(struct(f : F));
mk :: (fn(generic(F : Type), f : F, where(F <: (FnOnce() -> usize))) -> W(F))(W(F)(f : f));

main :: (fn() -> unit)({
  s := String.from("hello heap string, long");
  w := mk({ s }() => {
    t := s;
    t.len()
  });
  println((w.f)());
});
export(main);
```

`yo check` accepts it. AddressSanitizer: `attempting double-free`. One call is enough: the body owns `s` and drops it, and `w` drops the closure
with `s` at the end of `main`. More calls read the freed string as well.

The same through `self.f` in a member of an impl of `W(F)`, reached by a method call or by a bound, whether the impl says `where(F <: (Fn() -> usize))`,
`FnMut` or `duck(F)`. Refused already, by E0901 or E0602: moving `w.f` out, lending `&w.f` to an `Fn` parameter, and `self.f` in an impl with
`where(F <: (FnOnce() -> usize))`. A closure that owns no captures, or `Copy` ones only, is right.

Also a double free: a `Box(F)`, an `ArrayList(F)`, a closure lent as `&F` to a function with `duck(F)` or `F <: (FnOnce() -> usize)`, and the right ways to take the
closure out (`{ f } := w; f()`, `match(o.take(), .Some(f) => f(), ...)`, `pop()`), where the bound name was not consumed.

## Root cause

`_consume_fnonce_callee` (`src/evaluator/calls/function.yo`) refuses the call of an `FnOnce` closure in a field (E0901). It reads the kind from the
callable trait of the callee's type. In an instance the type of the field is the closure's own capture record, which has no trait, so the
call counts as one of an `Fn`. `is_fnonce_capture_struct` (`src/function-value.yo`) knows such a record.

For `f : &F` with an `FnOnce` bound the call of the instance also bound an owning twin beside the parameter, which only a by-value `f : F` has (`src/evaluator/calls/helper.yo`).

## Fix (v0.2.97)

`_consume_fnonce_callee` asks `is_fnonce_capture_struct` where the type has no trait, for a record whose captures are to be dropped. A slot that lends the
closure gets no owning twin. The help names two forms that compile. Tests: `tests/origins/unsound/once-closure-*.yo`; a `-pos` is right.
