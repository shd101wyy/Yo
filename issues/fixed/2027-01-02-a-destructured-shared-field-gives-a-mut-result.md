# A destructured `&` field gives a `&mut` result

**Severity:** S1 — safe code writes what a live `&` borrow reads: a use after free.

**Status:** fixed (v0.2.100). Found 2027-01-02. v0.2.99 has it.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
Holder :: (fn(comptime(p) : Origin) -> comptime(Type))(struct(r : &(String, p)));
get :: (fn(generic(p : Origin), x : Holder(p)) -> &mut(String, p))({
  { r } := x;
  &mut r.*
});
main :: (fn() -> unit)({
  mut(v) := String.from("a string that is long enough for the heap");
  r := v.as_str();
  get(Holder(v)(r : &v)).* = String.from("x");
  println(r);
});
export(main);
```

v0.2.99 compiles it, and AddressSanitizer reports `heap-use-after-free` at `println(r)`. The same with `return(&mut r.*)`, and with the result in the arms of `if`, `cond` or `match`.

## Root cause

`_projection_mode_error` (`src/evaluator/builtins/ptr-fns.yo`) asks whether the place of a `&mut` result is reached through `&mut`. For a name that a destructuring binds to a reference with a spelled origin it answers nothing: the origin says where the place lies, and the check took that for the whole answer. No other rule asked for the mode.

## Fix

The loan-facts pass refuses every write through a `&` reference in the finished body (`src/evaluator/loans/modes.yo`), E0908: a store, a move, a drop or a `&mut` of a place with a `&` step and no raw pointer after it.

Tests: `tests/origins/unsound/mut-result-through-a-destructured-holder*.yo`, three programs and a right one.
