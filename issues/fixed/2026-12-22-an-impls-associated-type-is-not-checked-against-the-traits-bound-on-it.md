# An impl's associated type is not checked against the bound the trait's `where` puts on it (use after free in safe code)

**Severity:** S1 — a safe program is accepted by `yo check` and reads freed memory: an `IntoIterator` impl may declare an `Item` its `IntoIter` does not yield, and a generic function typed by `C.Item` hands out the iterator's borrow as `static`.

- Filed: 2026-12-22, found while fixing `issues/fixed/2026-12-22-an-impls-associated-type-may-leave-out-an-origin-its-members-result-holds.md`, which covers a member's result and parameters and not this.
- Status: fixed 2026-12-23. Present in v0.2.91.

## Reproducer

`issues/repros/2026-12-22-an-impls-associated-type-is-not-checked-against-the-traits-bound-on-it.yo`. `Sr(p)`'s `IntoIter` is `W(p)`, whose `Item` is `&(i32, p)`, while `Sr(p)` declares `Item : &(i32, static)`; the prelude's `IntoIterator` has `where(Self.IntoIter <: Iterator(Item := Self.Item))`.

`yo check` exits 0. Compiled with `--sanitize address` (seed v0.2.91):

```text
ERROR: AddressSanitizer: heap-use-after-free on address 0x7c1ff65e0010
READ of size 4 at 0x7c1ff65e0010 thread T1
```

The bound is not checked for types either. Each of these impls is accepted by `yo check` as long as nothing calls it:

```yo
A :: struct(n : i32);
B :: struct(n : i32);
impl(B, IntoIterator(Item : u8, IntoIter : A, into_iter : (fn(self : Self) -> A)(A(n : i32(1)))));
```

`A` is not an `Iterator` at all. The same is accepted when `A` is an `Iterator(Item : i32)`, for a concrete and for a generic impl.

## Root cause

The trait's `where(Self.X <: Bound)` is stamped as a bound on the associated type's binder, which generic code reads as a fact. No impl path proves it: `check_self_constraints_violation_msg` (`src/evaluator/trait-checking.yo`) reads the trait's `where(Self <: X)` constraints only. `plans/reference/ASSOCIATED_TYPES.md` describes the check as part of the earlier TypeScript compiler; the self-hosted one does not have it.

## Fix

`_check_associated_type_bounds` (`src/evaluator/values/impl.yo`) runs once an impl is registered whole. It reads each bound the trait puts on an associated type at the impl (`Self` and the associated types replaced by what the impl gives), and `associated_type_bound_violation_msg` (`src/evaluator/trait-checking.yo`) checks it: the type implements the bound's trait (E0602), and each associated type the bound names is the same type (E0602) over the same origins (E0923). A bound on `Self` that names an associated type is checked the same way.

The origins must be equal where the bound's trait takes the associated type in (`_associated_type_is_covariant`). Where it only hands the type out, as `Iterator` does, an item that lives longer than the declared one is accepted.

The trait's bounds are recorded where its `where` is read (`register_trait_assoc_bound`). They cannot be read off the type variable the associated type is declared as: a function's own `where(I.Item <: Hash)` stamps its bound on that variable too.

The check found three impls in std that promised more than they gave: `IntoIterator` for `BTreeMap(K, V)`, `OrderedMap(K, V)` and `PriorityQueue(T)` left out the `Clone` that their iterators need. Each states it now.

A call's `where` had the same gap: `issues/fixed/2026-12-23-a-calls-bound-does-not-compare-the-origins-of-an-associated-type.md`.

## Test

`tests/origins/unsound/o7c-bound-item-*.yo` and `tests/impl-associated-type-bound.test.yo`.

Two details of the check:

- The impl states the bound for every value of its parameters, so an open `T` is compared as itself: `Item : i64` beside an iterator of `T` is E0602 at the impl.
- The body of `impl(It, Iterator(...))` can need the impl that names `It` as its `IntoIter`. A bound that fails while an impl of its type is being evaluated is judged when that statement ends (`_judge_waiting_bounds`, `src/evaluator/values/impl.yo`).

Tests: `tests/impl-associated-type-bound.test.yo`, `tests/cli-cases/check-associated-type-bound-judged-when-its-impl-ends`.
