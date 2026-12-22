# The type walks stop at a fixed depth and drop the loans of a type nested below it

**Severity:** S1 — a reference stored more than 16 to 24 type levels down (tuples, struct fields) holds nothing, and a write to the borrowed place is accepted: a use after free in safe code.

**Found:** 2026-12-22, by lane `v92-binding-ranges`, while removing the bounds of the expression walks (`issues/fixed/2026-12-22-the-origin-walks-stop-at-a-fixed-depth-and-drop-the-loans-below-it.md`).

## Reproducer

`issues/repros/2026-12-22-the-type-walks-stop-at-a-fixed-depth-and-drop-the-loans-below-it.yo` holds two functions. Each is accepted, and each, run alone under `--sanitize address`, is a heap-use-after-free: a reference stored into a binding 30 tuples down, and one stored 30 struct fields down.

```yo ignore
mut(h) := ((… (Option(&i32).None, i32(0)) …), i32(29));
h = ((… (Option(&i32).Some(ys.index(usize(0))), i32(0)) …), i32(29));
grow(&mut ys);
match(h.0.0 … .0, .Some(v) => println(v), .None => ());
```

At 3 levels both are E0911. Two rules lose their check the same way:

- E0911 for a `Drop` that reads a reference 37 struct fields down at the scope's end.
- E0923 for a store through a `&mut` whose origin is spelled 20 tuples down.

## Root cause

About 36 walks over a type (`type_carries_origin`, `type_reaches_user_drop`, `_spelled_origins_into`, `_invariant_origin_pairs` and their kin in `src/types/definitions.yo`, `src/types/utils.yo`, `src/evaluator/utils.yo`, `src/evaluator/calls/function.yo` and `src/evaluator/builtins/gen.yo`) return "no origin" past a depth of 8 to 32.

## Fix direction

The branch `v0293/type-walk-bounds` gives them one bound of 1024 levels and the stricter answer there. All four shapes are then rejected, but the check of the compiler becomes many times slower: `yo check src/evaluator/utils.yo` had not finished after 31 minutes of CPU time. Half of that is `_invariant_origin_pairs`. Its `seen` list holds the definitions on the current path only, so without the low bound it enumerates every path through a recursive type.

So the walks need to visit a type once: a set of the handles already answered (by identity, with the walk's mode), as `_TypeWalk` in `src/types/utils.yo` does, before the bound can go.

## Test

The four shapes are rows on that branch (`tests/origins/unsound/origin-depth-{stored-tuples,struct-fields,drop-field,invariant}.yo`, each with a `-pos` twin).
