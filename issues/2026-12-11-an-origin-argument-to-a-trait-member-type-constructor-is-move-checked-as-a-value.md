# An `Origin` argument to a trait member's type constructor is move-checked as a runtime value (E0901)

**Severity:** S3 — a declaration is accepted and its only use is rejected with advice that cannot be followed (`derive(Origin, Copy, Clone)` is not a thing a user can write on a builtin kind). Not S2: no shipped document says an origin-kinded trait member is supported (VERDICTS-108 D5).

- Filed: 2026-12-11 (GitHub #2404, decided in `plans/verdicts/VERDICTS-108-audit-issues-2401-2406.md` §5).
- Status: open. It is step 0 of P7 (lending iterators, `plans/backlog/BORROW_CHECKER_COMPLETENESS.md`, after 0.3). The fix merges alone only if P7's negative test (`lending-trait-two-items`, E0911) passes with it; otherwise it is P7 Generation A's first commit.

## Reproducer

`issues/repros/2026-12-11-an-origin-argument-to-a-trait-member-type-constructor-is-move-checked-as-a-value.yo`:

```yo
Lending :: trait(
  Item : (fn(comptime(p) : Origin) -> comptime(Type)),
  next : (fn(generic(p : Origin), self : &mut(Self, p)) -> Option(Self.Item(p)))
);
main :: (fn() -> unit)(());
export(main);
```

```text
$ yo check lend2.yo --std-path ./std
error[E0901]: use of moved value: cannot copy `p`, whose type `Origin` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed (a `&T` parameter or a `match`/`for` binding), and a borrow cannot give the value away. Take the parameter by value (`x : T`, without `&`) to own it.
  --> lend2.yo:3:77
  |
3 |   next : (fn(generic(p : Origin), self : &mut(Self, p)) -> Option(Self.Item(p)))
  |                                                                             ^
help: `p` has type `Origin`, which is neither `Copy` nor `Clone`, so it is move-only: give the type `derive(Origin, Copy, Clone)` to copy it implicitly, or move it (`sink(p)`).
```

Measured on develop `bf1505a0f` (the stage-1 binary of tree `93f05bf02`, whose `src/` and `std/` equal develop's). The same error for `L.Item(p)` in a generic function's signature (`where(L <: Lending)`).

## What does and does not fail

| Form | Result |
| --- | --- |
| a trait member `Item : fn(comptime(p) : Origin) -> comptime(Type)` declared, and supplied in an `impl` | checks clean |
| a plain comptime function over `Origin` applied in a signature, `RefOf(p)` | checks clean |
| a trait member of kind `fn(Type) -> Type` applied as `Self.Of(A)` | checks clean |
| a trait member of kind `fn(Origin) -> Type` applied as `Self.Item(p)` or `L.Item(p)` | E0901 |

## Root cause

The gap is only an `Origin` argument to a trait-member projection. The path that applies a projection (`Self.Item(p)`) runs the move check on `p` as if `p` were a runtime value passed by value; `p` is the compile-time kind value an origin parameter is, and the direct-call path for a plain comptime function treats it as one. The help text ("give the type `derive(Origin, Copy, Clone)`") is `move_only_help` in `src/evaluator/utils.yo`, written for a runtime value.

## Fix and tests

Make the projection-application argument check treat an `Origin` (and the other compile-time kinds) as the direct-call path does. Tests in `tests/`: a positive one (the trait above checks; an impl over `&mut [T]` windows runs) and the E0911 negative (two items of one `next` held at once). A positive-only merge is how a soundness hole would ship.

## Related

P7 has a second prerequisite the report missed: the associated-type registry is "keyed by (type id, label) with no trait discrimination and takes the FIRST match" (`std/prelude.yo`, the `DoubleEndedIterator` and `FromIterator` comments), and P7's blanket impl would give every iterator both `Iterator.Item : Type` and `LendingIterator.Item : fn(Origin) -> Type` on one type id. Recorded in the P7 prerequisites.
