# An impl above the impl of its trait's supertrait is refused

**Severity:** S2: `impl` registration is order-independent within a module, and this valid program was E0602 until its two impls were swapped.

Found 2026-12-25 while the clause of a subtrait's member was tested
([the sibling issue](2026-12-24-a-trait-clause-that-calls-a-sibling-member-resolves-it-at-another-instance-of-the-trait.md)).
The published v0.2.93 has it too. It would have refused every module that implements `IndexMut` above `Index` once
`IndexMut` requires `Index` (PROOF_KERNEL K-D14).

## Reproducer

```yo
Look :: trait(at : (fn(self : &Self, idx : usize) -> i32));
LookMut :: trait(put : (fn(self : &mut Self, idx : usize) -> unit), where(Self <: Look));
W :: struct(v : i32);
impl(
  W,
  LookMut(
    put : (fn(self : &mut Self, idx : usize) -> unit)({
      self.v = i32(idx);
    })
  )
);
impl(W, Look(at : (fn(self : &Self, idx : usize) -> i32)(self.v)));
```

```text
error[E0602]: Type "W" does not implement required constraint "Look" from trait "LookMut"'s where clause.
```

## Root cause

The check of `where(Self <: Look)` forces the type's pending impls before it refuses. While an impl of the type is
being evaluated, a request that names no member forces none of the others: an impl half registered must not be read
by another. The check runs inside `impl(W, LookMut(…))`, so it always asked in that state.

## Fix

The check forces the pending impls that declare a member of the supertrait, and else the type's derives
(`force_pending_supertrait_impls`, `src/evaluator/context.yo`).

Test: `tests/trait-instance-member.test.yo`, "a clause that calls a supertrait's member", whose
`impl(_Written, LookMut(usize)(…))` stands above `impl(_Written, Look(usize)(…))`.
