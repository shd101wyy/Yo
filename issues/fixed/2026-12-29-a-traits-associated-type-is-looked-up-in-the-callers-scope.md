# An associated type of a called member is looked up in the caller's scope

**Severity:** S1

A call of a trait's member whose result is `Self.Item`, in a body where the name `Item` means a variable: a default member of the trait, or an impl that forwards (`Out : C.Out`).

The body then had no verdict of the loan-facts pass, and the tree checker alone judged it, with the holes it had in
v0.2.95. The program below was accepted by both checkers and is a use after free (ASan: stack-use-after-scope); the same
statements in a body that has a verdict are refused (E0911). v0.2.95 accepts it too.

## Reproducer

`tests/origins/unsound/no-verdict-default-member-over-an-associated-type.yo` (the right program of the shape is `no-verdict-default-member-over-an-associated-type-pos.yo`),
`tests/origins/unsound/no-verdict-forwarding-impl-of-an-associated-type.yo`

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
Got :: trait(
  Item : Type,
  (first : (fn(self : &Self) -> Self.Item)) ?= (
    self -> {
      y_ := i32(1);
      mut(h_) := ArrayList(&i32).new();
      h_.push(&y_);
      {
        x_ := i32(7);
        mut(z_) := ArrayList(&i32).new();
        z_.push(&x_);
        h_.extend_from_slice(z_.as_slice());
      };
      println(&h_(usize(1)).*);
      self.at(usize(0))
    }
  ),
  at : (fn(self : &Self, i : usize) -> Self.Item)
);
C :: struct(n : i32);
impl(C, Got(Item : i32, at : (fn(self : &Self, i : usize) -> i32)(self.n + i32(i))));
main :: (fn() -> unit)({
  println(&C(n : i32(4)).first());
});
export(main);
```

`YO_YIR=survey yo check <file>` prints:

```text
[loan-facts] no verdict on <file>: s1: two types of different shapes: `Item` and `i32` differ at `Item` and `i32`
```

## Root cause

`_trait_signature` (`src/evaluator/yir-build/calls.yo`) reads the call by the member as its bound writes it, `at(self : &Self,
i : usize) -> Item`, and binds each variable of it by its NAME in the caller's scope (`_in_scope`). That is right for `T` of
`where(S <: Src(T))`, a name of the caller. `Item` is a name of the callee's trait. In a default member and in a forwarding
impl the caller's scope has an `Item` too, which stands for the variable itself: the probe build prints `Item := Item`. The
call's own signature has the type, `i32`.

A caller whose scope has another type under that name would be read with that type; no program that shows it is known.

## Fix (v0.2.97)

A member that uses an associated type of its trait (`_names_associated`) is read by the impl's signature, which has the type,
and a variable of the member's that the caller's scope gives back as itself (`_is_the_variable`) counts as not bound.

The second statement of "Root cause" is closed by the first of the two: such a name is not looked up in the caller's scope
any more.
