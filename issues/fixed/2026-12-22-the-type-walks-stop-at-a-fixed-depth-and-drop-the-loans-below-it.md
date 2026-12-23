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

## Fix

- The walks share one bound, `TYPE_WALK_MAX_DEPTH` (1024, `src/types/definitions.yo`), a backstop for the stack. A walk that answers yes or no gives the stricter answer there. A walk that collects names stops there; the assignment rule still rejects a reference stored 1100 tuples down (E0923, checked by hand: that check takes 3 minutes, so it is not a row).
- With the higher bound alone, `yo check src/evaluator/utils.yo` had not finished after 31 minutes of CPU time. `_invariant_origin_pairs` and `_type_arg_in_invariant_position` remembered only the definitions on the current path, so they enumerated every path through a recursive type. `_NominalSeen` now also keeps the instances that a walk has finished, by identity and per mode, and each is walked once. The same check takes 327 s of user time, against 378 s before the change, and `src/evaluator/builtins/gen.yo` 628 s against 722 s.

## Test

`tests/origins/unsound/origin-depth-{stored-tuples,struct-fields,drop-field,invariant}.yo`, each with a `-pos` twin.
