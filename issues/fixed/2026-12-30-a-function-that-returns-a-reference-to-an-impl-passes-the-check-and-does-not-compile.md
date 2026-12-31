# A function that returns a reference to an `Impl(...)` passes `yo check` and does not compile

**Severity:** S2

**Status:** fixed in v0.2.98.

`-> &Impl(Tr)` was accepted as a result type, and no caller could be told the type behind it. `yo compile` ends with E1301 ("the emitted C
for `__yo_user_main` contains an untranspiled expression"). `yo check` accepts the program, and with it what the borrow rules refuse: the
loan pass has no verdict on a body whose value does not have the type of its result (V4), and the tree checker sees nothing in the call.

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ Cell } :: import("std/sync/cell");
Sink :: (fn(comptime(A) : Type) -> comptime(Trait))(trait(put : (fn(self : &Self, a : A) -> unit)));
K :: (fn(comptime(p) : Origin, comptime(T) : Type, where(T <: Copy)) -> comptime(Type))(struct(c : &(Cell(Option(T)), p)));
impl(generic(p : Origin, T : Type), where(T <: Copy), K(p, T), Sink(T)(put : (fn(self : &Self, a : T) -> unit)(self.c.set(.Some(a)))));
same :: (fn(generic(T : Type), f : &Impl(Sink(T)), like : T) -> &Impl(Sink(T)))(f);
go :: (fn(generic(T : Type), f : &Impl(Sink(T)), v : T) -> unit)({
  h := same(f, v);
  h.put(v);
});
main :: (fn() -> unit)({
  c := Cell(Option(Option(&str))).new(.None);
  {
    s := String.from("hello heap string");
    go(&K(c, Option(&str))(c : &c), Option(&str).Some(s.as_str()));
  };
  match(c.get(), .Some(.Some(x)) => println(x), _ => ());
});
export(main);
```

**Cause.** `Impl(...)` in a result is the one type that the body gives, known to a caller where it is the whole result (decision
`GENERATORS.impl-whole-type`, E0644). The reference form went around the test: its type is evaluated as the referent alone.

**Fix.** `_reject_reference_to_impl` (`src/evaluator/types/function.yo`): E0644. The function names the type:
`fn(generic(T : Type), v : &T, where(T <: Tr)) -> &T`. A parameter `v : &Impl(Tr)` stays.

A body without a verdict is an error under `YO_BORROW_FACTS=pass` now, where only the pass decides (`note_no_verdict`,
`src/evaluator/loans/rejections.yo`).

**Tests.** `tests/impl-inside-a-type.test.yo`, "a reference to a value of a trait as the result".
