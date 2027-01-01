# A `&mut Dyn(Trait)` of a type with a generic impl is E0908 on an internal name

**Severity:** S2 (a valid program is refused)

**Fixed:** v0.2.100, with `tests/dyn-of-a-generic-impl-with-a-mut-receiver.test.yo`.

**Since:** v0.2.97 at the latest; older releases were not tried. Seen by a reader of the
prover's examples.

```yo
{ ArrayList } :: import("std/collections/array-list");
Sink :: trait(put : (fn(self : &mut Self, n : i32) -> unit));
All :: (fn(comptime(T) : Type) -> comptime(Type))(struct(items : ArrayList(i32), tag : T));
impl(
  generic(T : Type),
  All(T),
  Sink(
    put : (
      (self, n) -> {
        self.items.push(n);
      }
    )
  )
);
main :: (fn() -> unit)({
  mut(sink) := All(bool)(items : ArrayList(i32).new(), tag : true);
  (d : &mut Dyn(Sink)) = dyn(&mut sink);
  d.put(i32(3));
});
export(main);
```

```text
error[E0908]: Cannot pass `__yo_dyn_receiver_put` as the `self : &mut Self` receiver:
`__yo_dyn_receiver_put` is a `match` or `for` binding, which borrows its value, and holds
data (All(bool)) that its owner still holds. …
  --> main.yo:1:1
```

A type over an origin (`Adder(x)`, with a `&mut(i32, p)`) had the same text. It is refused
still, as one without a generic impl is: a `Dyn(Sink)` holds only references that live as
long as the program, E0912.

## Cause

A method of a generic impl gets its vtable entry from a call that the evaluator makes up
(`_generic_impl_method_for_dyn`, `src/evaluator/values/dyn.yo`). Its receiver was a
variable that does not own its value, which reads as a `match` or `for` binding, and
such a binding may not be lent `&mut`. The arguments after it were owned already.

## Repair

The receiver is an owned local too.
