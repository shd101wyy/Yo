# The members of an impl for every argument are not compared with the trait's

**Severity:** S1 (a check is skipped without a word; a wrong result in a generic function)

**Found:** 2026-12-31, by programs written to be refused. v0.2.97 and v0.2.98 have it too.

```yo
{ println } :: import("std/fmt");
Get :: trait(get : (fn(self : &Self) -> i32));
P :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
impl(generic(T : Type), P(T), Get(get : (fn(self : &Self) -> bool)(true)));
show :: (fn(generic(X : Type), x : &X, where(X <: Get)) -> unit)({
  v := x.get();
  println(`${v}`);
});
main :: (fn() -> unit)({
  p := P(i32)(v : i32(1));
  show(&p);
});
export(main);
```

It printed `true`; `Get` promises an `i32`. An `impl(P(i32), Get(…))` with the
same member is E0602. Accepted as well:

- a member with a parameter less than the trait's;
- a member that has a type parameter of its own, also in an impl for one type:
  `(fn(generic(T : Type), self : &Self, t : T) -> i32)` for a trait's `… -> T`;
- `where(Item <: !Copy)` in a trait, with `Item : i32` in the impl.

## Cause

`_c3_eval_colon_pair` (`src/evaluator/values/impl.yo`) compared the two types
only when neither held a type variable, and left the others "to the call-site
checks", which read the member's own type. `_c2_eval_inner_field`, its twin for
a generic impl, compared nothing. A negative bound on an associated type was
not recorded (`register_trait_assoc_bound`).

## Repair

`_check_member_type` (`src/evaluator/values/impl.yo`) compares every member of
every impl. Without type variables it is the comparison as before. With them the
two types have to be identical:

- a type variable of the impl is the same one on both sides;
- the type parameters of the member correspond to those of the trait's member by
  their position, whatever their names;
- `T.Item` on both sides is one type (`are_member_types_identical`, `src/types/compatibility.yo`);
- a function with type parameters that the trait's member does not have is
  compared at the types that the trait gives its parameters;
- the type of a body stands for the trait's `Impl(...)` when it meets the bounds.

A denied bound on an associated type (`where(Self.Item <: !Copy)`) is recorded
and judged at the impl, as a bound is.

Not compared: the length of an array where one side has it as a type variable,
and `T.Item` with `U.Item`. A call at concrete types compares both.

Tests: `tests/generic-impl-members.test.yo`.
