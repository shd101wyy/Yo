# An impl's associated type is not checked against the bound the trait's `where` puts on it (use after free in safe code)

**Severity:** S1 — a safe program is accepted by `yo check` and reads freed memory: an `IntoIterator` impl may declare an `Item` its `IntoIter` does not yield, and a generic function typed by `C.Item` hands out the iterator's borrow as `static`.

- Filed: 2026-12-22, found while fixing `issues/fixed/2026-12-22-an-impls-associated-type-may-leave-out-an-origin-its-members-result-holds.md`, which covers a member's result and parameters and not this.
- Status: open. Present in v0.2.91.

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

After a trait entry's associated types are evaluated (`_eval_entry_associated_types`, `src/evaluator/values/impl.yo`), check each one against the bounds its binder carries, with `Self` and the sibling associated types read in: the type must implement the trait, and an `Item := T` constraint must be the same type with the same origins at every position (`_type_origin_excess` with an exact position compares them).

## Test

The reproducer as a must-reject row in `tests/origins/unsound/`, with an accept control whose `Item` is `&(i32, p)`, and the two type mismatches above as `comptime_expect_error` cases.
