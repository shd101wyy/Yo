# A value of a type parameter bound to a reference cannot be returned in a holder over another origin

**Severity:** S2: a valid program is refused.

- Filed: 2026-12-23, by lane `v0293/mut-reborrow`, on a build of develop `2f247cc007`.
- Status: fixed in v0.2.100.

## Reproducer

```yo ignore
K :: (fn(comptime(T) : Type, comptime(p) : Origin) -> comptime(Type))(struct(v : T, k : &(i32, p)));
moved :: (fn(generic(T : Type, q : Origin), v : T, k : &(i32, q)) -> K(T, q))(K(T, q)(v : v, k : k));
main :: (fn() -> unit)({
  mut(xs) := i32(1);
  k := i32(1);
  _a := moved(&mut xs, &k);
});
```

```text
error[E0923]: Cannot return a value holding `v`: the result is declared `K(&mut i32, origin(q))`, whose origin does not name `v`, and a result points only into the places its origin lists.
```

The result type is `K(T, q)`: `v` is a `T`, and `T`'s own origin is part of it. A `T` copied out of a `v : &(T)` is accepted.

## Root cause

`return_check` (`src/evaluator/utils.yo`) reads the origins the instance's result type spells, `q`, and asks whether the parameter `v` names one of them. Nothing tells it that `v`'s type is `T` and that the result holds a `T`.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-value-of-a-type-parameter-bound-to-a-reference-cannot-be-returned-in-a-holder-over-another-origin.yo` (`scripts/origins-unsound.sh`).
