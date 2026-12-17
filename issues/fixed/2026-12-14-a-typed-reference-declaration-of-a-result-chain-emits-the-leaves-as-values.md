# A typed reference declaration of a `cond`/`match`/block emits its binding leaves as values

**Severity:** S2 — `(a : &mut S) = cond(c => m1, true => m2)` (and `(a : &S) = cond(...)`, `(a : &mut S) = { m }`)
type-checks but its C does not compile, so a valid program cannot be built.

Found 2026-12-14 on lane `v0289/armref` while settling the second reader's Q3 (is the annotated form rejected?).
Develop (seed `yo 0.2.88`) has the same defect.

## Reproducer

```yo
f :: (fn(m1 : &mut i32, m2 : &mut i32, c : bool) -> unit)({
  (a : &mut i32) = cond(c => m1, true => m2);
  a.* = i32(1);
  m1.* = (m1.* + i32(10));
});
main :: (fn() -> unit)({
  mut(x) := i32(0);
  mut(y) := i32(0);
  f(&mut x, &mut y, true);
});
export(main);
```

`yo check`: evaluator OK. `yo compile`:

```text
q3run.c:2311:46: error: incompatible integer to pointer conversion assigning to 'int32_t *' (aka 'int *') from 'int32_t' (aka 'int'); take the address with & [-Wint-conversion]
q3run.c:2314:46: error: incompatible integer to pointer conversion assigning to 'int32_t *' (aka 'int *') from 'int32_t' (aka 'int'); take the address with & [-Wint-conversion]
yo: error: compile: C compiler failed (exit 1) on q3run.c
```

The check-time semantics are sound: the declaration reborrows what the leaves hold (`bind`, N2b's binding
freeze), so a write of `m1` or `m2` while `a` lives is E0911, and `m1.* = …` after `a`'s last use is accepted.

## Root cause

The typed declaration is evaluated by `evaluate_assignment` (`src/evaluator/exprs/assignment.yo`), not by the `:=`
path. Its right-hand side is evaluated under the expected type `&mut i32`, which reads each arm's `m1` as the
reference. But only the `:=` path (R-TAIL, `ref_chain_leaves_of`) notes the leaves for codegen
(`note_chain_ref_leaves`), and `chain_leaf_pointer_code` (`src/codegen/exprs/dispatch.yo`) emits an un-noted
reference-binding leaf as its place `(*m1)`: an `int32_t` stored into the `int32_t *` result temporary.

## Fix

Fixed 2026-12-14 on `v0289/armref`. A typed declaration of a reference whose right-hand side is a result chain
of references takes R-TAIL's leaves: they are registered while the chain is evaluated and noted for codegen, so
each binding leaf is emitted as the pointer it holds. The reborrow semantics are unchanged; that they differ from
`:=`'s move and from the manual is part of
`issues/fixed/2026-12-13-an-annotated-reference-binding-of-a-projection-call-is-e0901.md`.

## Test

`tests/origins/reference-read-rule.test.yo`: `_rr_typed_chain` (`cond`, `&mut`), `_rr_typed_block` (`{ m }`) and
`_rr_typed_shared` (`cond`, `&`) build and run ("A typed reference declaration of a result chain reborrows its
leaves"); `_rr_typed_chain_alias` keeps a write of `m2` while `a` lives rejected.
