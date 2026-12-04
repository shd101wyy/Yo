# An unmet bound on a constructed trait prints the trait's members instead of its name

**Severity:** S3 — E0602 for `where(T <: Ord(T))` or `Eq(T)` shows a page of member signatures where `Ord(_NoOrd)` belongs; the reader has to recognise the trait from its operators

Found by GENERIC_CONTRACT_MODEL GCM-0a (`Bounded` now declares `Ord(T)`).

## Reproducer

`tmp/fixme.yo`:

```yo ignore
_NoOrd :: struct(a : i32);
need :: (fn(generic(T : Type), x : T, where(T <: Ord(T))) -> T)(x);
main :: (fn() -> unit)({
  y := need(_NoOrd(a : i32(1)));
});
export(main);
```

`yo check tmp/fixme.yo` (yo 0.2.83):

```text
error[E0602]: Type _NoOrd does not implement required trait (< : fn(lhs : &Self : ((== : fn(lhs : &Self, rhs : &_NoOrd) -> bool, != : fn(lhs : &Self, rhs : &_NoOrd) -> bool)), rhs : &_NoOrd) -> bool, <= : fn(lhs : &Self, rhs : &_NoOrd) -> bool, > : fn(lhs : &Self, rhs : &_NoOrd) -> bool, >= : fn(lhs : &Self, rhs : &_NoOrd) -> bool, cmp : fn(lhs : &Self, rhs : &_NoOrd) -> Ordering, max : fn(self : Self, other : Self) -> Self, min : fn(self : Self, other : Self) -> Self).
  --> tmp/fixme.yo:2:47
```

`where(T <: Eq(T))` prints `(== : fn(lhs : &Self, rhs : &_NoOrd) -> bool, != : …)` the same way. A trait
declared with `::` (`Hash`, `Integer`) prints its name: `does not implement required trait Hash`.

## Root cause

`_unmet_trait_message` (`src/evaluator/types/function.yo`) renders the bound with `type_to_string`.
`Ord(T)` and `Eq(T)` are trait constructors: the `TraitT` they return comes from an anonymous
`trait(...)` inside a compile-time function, so it carries no name and `type_to_string` falls back
to the member list. The constructor's name and arguments (`Ord`, `_NoOrd`) are known where the
bound is evaluated but are not kept on the `TraitT`.

## Fix direction

Record the constructor application (`Ord(_NoOrd)`) on a trait built by a trait constructor and
render that in diagnostics; the member list is useful only for an anonymous `trait(...)` literal.
A test asserts the E0602 text names `Ord(_NoOrd)`.
