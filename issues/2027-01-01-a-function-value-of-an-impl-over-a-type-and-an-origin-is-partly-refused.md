# A function value of an impl over a type and an origin is partly refused

**Severity:** S2: a valid program is rejected, with the workaround of a call by name or a closure.

**Status: OPEN.** Found 2027-01-01 by lane s2-generics. v0.2.98 gives C that does not compile for each program here.

## Reproducer

```yo
{ println } :: import("std/fmt");
_Slot :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(dst : &mut Option(&(T, p))));
impl(
  generic(T : Type, p : Origin),
  _Slot(T, p),
  put : (fn(self : &mut Self, v : &(T, p)) -> unit)({
    self.dst.* = .Some(v);
  })
);
main :: (fn() -> unit)({
  a := i32(1);
  mut(slot) := Option(&(i32, a)).Some(&a);
  mut(s) := _Slot(i32, a)(dst : &mut slot);
  f := _Slot(i32, a).put;
  f(&mut s, &a);
  match(slot, .Some(r) => println(`${r.*}`), .None => println("none"));
});
export(main);
```

That program is accepted since v0.2.100 (`tests/origins/accepted/a-function-value-of-an-impl-over-a-type-and-an-origin-is-partly-refused.yo`): its E0909 came from the tree borrow checker, which is deleted. Two forms are still refused:

- With `get : (fn(self : &Self) -> &(T, p))` of such a type, `f(&v).*` is accepted and `r := f(&v)` is E0951, "the projection borrows no argument".
- The one over a type that holds a reference, below.

The facts pass reads `a` in the type of `f` as an origin of each call, as an origin parameter (`_foreign_var`, `src/evaluator/loans/derive.yo`; until 2027-01-01 it had no verdict on `main`).

No unsound program is accepted: what is refused is refused by a coded error.

An impl over a type alone is concerned when that type holds a reference. Where `take_from : (fn(self : &mut Self, o : &Self) -> unit)({ self.v = o.v; })` belongs to `Bx(E)`, `f := Bx(&T).take_from;` is E0923, also in a right program. The call by name, `dst.take_from(&src)`, is accepted. The unsound program of this shape is `tests/origins/facts/review/sr-generic-lend-function-value.yo`: it was E0911 at the call and is E0923 since the function value has a type of its own. In v0.2.96 the right program passes `yo check` and its C does not compile.

## Root cause

`hold_instance_function` (`src/evaluator/calls/closure-type.yo`) makes a function that forwards to the instance's, typed as the member is at `_Slot(i32, a)`. A function's own type cannot name `a`, a local of the frame it is made in. An impl whose binders are origins alone needs no such function and is not concerned.

## What was tried

The forwarding function typed over the impl's own binder, `(self : &mut _Slot(i32, p), v : &(i32, p))`, with its body calling `_Slot(i32, p).put` through a compile-time name in the function's environment. The store is accepted then, but:

- the facts pass says `the origin p is not in scope`: the function's type has to declare `p` among its `forall` binders, as `fn(generic(p : Origin), ...)` does, for a call to give it a value;
- the result of `get` is E0912 at the call, for the same reason;
- a compile-time local in the environment of the forwarding function made its caller fail rule V8, for `Option(i32).unwrap_or` too: the callee has to be written another way.
