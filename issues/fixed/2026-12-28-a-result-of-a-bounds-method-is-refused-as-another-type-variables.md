# What a bound's method returns is refused where the bound gives the very type

**Severity:** S2

A right generic function is E0923 since the loan-facts pass decides (#2857). Found by develop's battery
(`tests/internal/yir-build-calls.test.yo`, its program `traits`).

## Reproducer

```yo
Pull :: (fn(comptime(T) : Type) -> comptime(Trait))(trait(pull : (fn(self : &Self) -> T)));
bound :: (fn(generic(S : Type, T : Type), s : &S, where(S <: Pull(T)), where(T <: Copy)) -> T)(s.pull());
```

At an instance whose `T` is a reference (`T := &i32`):

```
error[E0923]: … `s.pull()` …
```

## Root cause

In an instance each position of a type variable is an origin of its own, and a body may put what `S` holds where `T`
is held only when the signature says so. The pass read that from the bounds for a STORE (`S <: Push(T)`: a `T` may go
into an `S`), and not for what a bound's member GIVES its caller. `S <: Pull(T)` says that the `T` which `pull`
returns comes out of the `S`, so whatever the `S` holds there may be in the result.

## Fix

`bound_flows` (`src/evaluator/loans/relate.yo`) enters, for each member of the bound, a flow from what the member takes
to each variable that it returns or fills through a `&mut` parameter, when the function's own result has that variable.
`Self` in a member is the bounded variable, so `D <: From(S)` lets `(D <: From(S)).from(v)` hold what `v` does. The caller
is asked for the same flows (`_bound_stores`, `loans/derive.yo`), so a caller that takes `S` and `T` from places of
different life is refused.

## Tests

`tests/origins/facts/review/bound-gives-*`: one binder, `Iterator(Item := T)`, an option of it, a result written through a
`&mut`, a value made by `D <: Make(S)`, a function value's result and a list of items are accepted; the same with a source
that ends first, or a source moved, is E0911 at the caller; a result over a variable that no bound relates to the source
stays E0923. `tests/generic-trait-instance.test.yo`, "a generic function returns what a member of its bound gives, at a
reference", runs three of them.

## Why no test of the language suite saw it

The suite has seven generic functions of the shape: `_first_of` (`iterator-combinators`), `_sound_sum`, `_sound_collect`
and `_sound_map_all` (`type-soundness`), `echo_generic` (`opaque-impl-member`), `_witness_convert` (`impl`) and
`_through_neg` (`primitive-operator-impl-body`). Each is called at `i32`, `i64`, `usize` or a type that holds no reference,
and there no position has to be related. The program of `yir-build-calls` is the one with `T := &i32`.
