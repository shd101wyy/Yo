# A function value goes to a slot whose type says less of its origins

**Severity:** S1 (use after free in a program that `yo check` accepts)
**Status:** FIXED

## Reproducer

```yo
{ println } :: import("std/fmt");
Slot :: Option(&i32);
ties :: (fn(generic(q : Origin), into : &mut Option(&(i32, q)), from : Option(&(i32, q))) -> unit)({
  into.* = from;
});
Free :: (fn(into : &mut Slot, from : Slot) -> unit);
Holder :: struct((f : Free) ?= ties);
main :: (fn() -> unit)({
  holder := Holder();
  f := holder.f;
  (mut(held) : Slot) = .None;
  {
    short := Box.new(i32(7));
    f(&mut held, .Some(&short.*));
  };
  match(held, .Some(n) => println(n), .None => println("none"));
});
export(main);
```

`ties` keeps its second argument in its first. `Free` leaves the two independent, so the call through `holder.f` lends
`short` for the call alone, and `held` is read after `short` is freed. An argument, a written field, an assignment and a
result of the same kind were E0923.

Other ways in: an element of an array literal, `ArrayList(Free).from(Array(Free, usize(1))(ties))`, a default in a
generic struct, and a function type inside another one: a function that returns `ties` where one that returns a `Free`
is wanted, or the parameter of a function that is itself an argument, also through an `Impl(Fn(...))` or a `Dyn`.

## Cause

`raise_function_value_origin_mismatch` (`src/evaluator/trait-checking.yo`) is asked by each form of a store for itself,
and these forms did not ask. It also stopped at the first function type and did not compare those in its slots. The
loans pass saw nothing: a function type has no position, so no flow carries what it says.

## Fix

The pass reads the finished body, where each move of a value is an operand with a type that goes to a place with a
type, and compares the two (`src/evaluator/loans/function-flows.yo`, `function_fits` in `loans/ties.yo`). A function in
a constant is a row of `Body.data`, whose type is its place's. A mismatch is E0923 and names the origin that two
places of the function have. The evaluator's check stays for its message, which names the slot.

At the value's own function type a function that ties less than the slot says still fits. A function type nested in a
parameter or a result has to say the same on both sides, up to the names. That refuses some right programs: a function
that returns a function that ties less than the wanted one says.

The type of an instance's member bound without a type (`f := _Slot(a).put`) names `a` in `self` and leaves the binder
of its `impl` in the other parameters. Such a name, which neither the signature nor the body declares, is taken for the
same origin as the others of its kind, so a copy of `f` fits and a type that leaves the two independent does not.
v0.2.99 accepts the wrong programs of this form (`function-value-slot-member-*.yo`); the other forms its tree checker refuses (E0911).

Found beside it: a `yield` of a function value was E1301 in a body that is judged (`_suspend`, `loans/derive.yo`): what a
function takes at each call was asked for a named origin.

## Tests

`tests/origins/unsound/function-value-slot-*.yo`, each with a right twin.
