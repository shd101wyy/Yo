# A `Dyn` forgets the origins that its trait names

**Severity:** S1: a read of freed memory in a program without `unsafe`. v0.2.99 accepts several of the programs too.

**Status: FIXED** in v0.2.100 (2027-01-02). Found 2027-01-02 by a second reading of the loan-facts pass.

```yo ignore
impl(generic(q : Origin), Last(q), Sink(Option(&(i32, q)))(take : ((self, v) -> { self.o = v; })));
feed :: (fn(generic(q : Origin), s : &mut Dyn(Sink(Option(&(i32, q)))), v : Option(&(i32, q))) -> unit)(s.take(v));
// main
mut(s) := Last(x)(o : .None);
{
  y := Box.new(i32(7));
  feed(dyn(&mut s), .Some(&y.*));
};
// s.o points to the freed `y.*`
```

## The question, asked once for the family

Which places of a trait's arguments and of the hidden type may a call through a `Dyn` write, and is each tied to the value
behind it?

| Where | Before | Now |
| --- | --- | --- |
| `dyn(...)`, a place with a type variable of the impl | tied | tied |
| `dyn(...)`, a place with an origin parameter of the impl | not tied: `_kept_by` and `_any_between` asked for a variable alone | tied |
| `dyn(...)`, through a `&mut` parameter, a callback, an associated type, a supertrait's member | not asked | tied, or refused |
| `dyn(...)`, two places with one origin in the impl (a parameter and the result, or two parameters) | the evaluator asked it of two parameters | refused where the `Dyn` leaves them independent |
| `dyn(...)` of a function or a closure | not asked | the check of every function slot, and the same rule |
| `dyn(...)` of an `Impl(...)` or a type variable | not asked | by its bounds, and refused where they name an origin |
| one `Dyn` to another: argument, result, binding, field, element, `Box`, `upcast` | not asked | the two say the same of their places, or it is refused |
| `downcast` | `static` through a `&mut` alone | `static` in a cell too (`2027-01-02-a-downcast-through-a-shared-dyn-forgets-the-origin-in-a-cell.md`) |
| what a member gives out under a name | `static` in the value | the same |

## Root cause

`Dyn(Tr(args))` has one position, the reference's own, so the facts of the pass follow none of the origins in `args`. That
is sound only if the members do for every origin, and `dyn(...)` did not prove that.

## Fix

`plans/backlog/LOAN_FACTS_PASS.md` §6.3b has the rule. `_Mark` (`loans/ties.yo`) is what a member says of one place;
`_any_by_member`, `hidden_fits` and `function_fits` compare at `dyn(...)`, `dyns_fit` from one `Dyn` to another.

Not done: loans do not flow out through a `Dyn`, so `&mut Dyn(Iterator(Item :: &T))` over an iterator that borrows a list is
refused, as it was. That needs positions of their own for the arguments of the trait.

Tests: `tests/origins/unsound/dyn-names-*.yo`.

## A coroutine behind a `Dyn`

The first repair was wrong about coroutines in both directions.

- A coroutine that holds no borrow was refused (E0923) behind a `Dyn(Coroutine(i64)(...))`. Its type is a struct that no type constructor made, and the search for its impls took the prelude's one for `Box(C)` as one of them (`_impl_as_written`). Such a type has only the impls for itself now.
- A coroutine that keeps an argument of `resume` in its frame was accepted behind a `Dyn(Coroutine(Option(&(i32, q)))(...))`, and read freed memory. The type of a coroutine has one position for all that it holds and names no origin there, so what comes in under a name counts as kept.

An argument without a name in its type (`Coroutine(&i64)`) is lent for one `resume`, and such a coroutine is accepted. A future has no place behind a `Dyn` (E0614).

## A wrapper that has the trait by a bound

`impl(generic(C, R), where(C <: Sink(R)), W(C), Sink(R)(...))` takes an `R` that the type `W(C)` does not write, and the walk over the impl's variables did not meet it. So a `W` of a value that keeps its argument was accepted, and read freed memory; the prelude's impl for a `Box` of a coroutine is of this form. The walk now has the variables that stand in two traits of an impl, and `R` is what the `Dyn` says it is. The same wrapper met the bound `S <: Sink(Option(&i32))` of a function, which is asked with a reference of any origin; v0.2.99 accepts that one, and the `Dyn` of a `&self` member that writes a cell. That also repairs two refusals of right programs: a `W` that borrows, behind a `Dyn(Sink(i32))`, and a type that borrows and has the trait for two different arguments.

Tests: `tests/origins/unsound/dyn-names-coroutine-*.yo`, `dyn-names-sink-of-a-wrapper.yo`, `dyn-names-sink-of-a-wrapper-in-a-cell.yo`, `bound-sink-of-a-wrapper.yo`, `dyn-names-wrapper-pos.yo` and `tests/coroutines.test.yo`.
