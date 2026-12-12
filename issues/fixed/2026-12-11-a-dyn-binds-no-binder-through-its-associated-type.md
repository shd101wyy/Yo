# A `Dyn` binds no binder through its associated type: `Dyn(Iterator(Item := i64)) <: Iterator(Item := A)` leaves `A` open

**Severity:** S2 — a valid program is rejected: a generic function or impl
whose bound reads the item of an erased iterator (`where(I <: Iterator(Item
:= A))` at `I := Dyn(Iterator(Item := i64))`) cannot infer `A`, so a
`Box(Dyn(Iterator(...)))` is neither a `for` source nor an argument to such a
function.

- Filed: 2026-12-11 by lane `gen23` (v0.2.88, GENERATORS G-2), while adding
  the prelude's `Box(I) <: Iterator`: `for(b, …)` over a
  `Box(Dyn(Iterator(Item := i64)))` was E0610.
- Status: fixed in the same PR.

## Reproducer

`tmp/fixme.yo` on the v0.2.87 seed with the tree std:

```yo
Count :: struct(i : i64, n : i64);
impl(
  Count,
  Iterator(
    Item : i64,
    next : (fn(self : &mut Self) -> Option(i64))(
      cond(
        (self.i >= self.n) => .None,
        true => {
          self.i = (self.i + i64(1));
          .Some(self.i)
        }
      )
    )
  )
);
first :: (fn(generic(I : ?Sized, A : Type), x : &mut I, where(I <: Iterator(Item := A))) -> Option(A))(x.next());
main :: (fn() -> unit)({
  (mut(b) : Box(Dyn(Iterator(Item := i64)))) = dyn(Box.new(Count(i : i64(0), n : i64(3))));
  _r := first(&mut b.*);
});
export(main);
```

```text
error[E0613]: Cannot infer the type parameter "A" of this call: it appears in the result type Option(A), and neither an argument nor the expected type determines it. Annotate the binding the result lands in, or pass the type with generic(...).
  --> tmp/fixme.yo:9:9
```

The same bound with a concrete item, `where(I <: Iterator(Item := i64))`, passes.

## Root cause

`type_implements_trait`'s step 5 (`src/evaluator/trait-checking.yo`) answers a
`Dyn` by its trait list: a listed trait with the asked trait's id is a match,
returned at once with the caller's env. The asked trait's associated-type
constraints were never checked, so `Item := A` bound nothing (and a `Dyn`
whose `Item` differs from a concrete constraint was answered yes as well).
`_bound_assoc_type`, which reads an associated type off a type variable's or
an opaque type's own bound, did not read a `Dyn`'s list.

## Fix

Step 5 runs `_check_associated_type_constraints` on the match and answers
with its verdict and env; `_bound_assoc_type` reads a `Dyn`'s trait list as a
type variable's bounds. Tests: `tests/generators.test.yo`, "a box of an
iterator is an iterator" (`for` over a `Box(Dyn(Iterator(Item := i32)))`
through the prelude's `Box(I) <: Iterator`), and the corpus row
`gen-box-dyn-at-slot` in `target` mode.
