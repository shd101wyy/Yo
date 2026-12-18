# A generic callee first specialized inside an `assert` is checked as a specification

**Severity:** S2 — a valid `assert` is rejected with E0928 or accepted depending only on whether a generic callee in its condition was already specialized at another site; binding the value first is the workaround.

Found 2026-12-14 while writing the doc-comment examples of `ArrayList.dedup_by`
(`v0290/std-filler`), on develop `8f192757d` with the v0.2.88 seed.

## Reproducer

`tmp/fixme.yo` (any file with no verify pragma; `yo check` treats it as a
verify target, so an `assert` predicate is a specification):

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  xs := ArrayList(i32).from([i32(1), i32(4), i32(5)]);
  assert(!(xs == ArrayList(i32).from([i32(1), i32(4)])), "fresh N=2 specialization inside the assert");
});
export(main);
```

```
$ yo check tmp/fixme.yo
error[E0928]: '(Self.with_capacity)' has a contract, so its body is not its meaning, and a specification cannot call it: the contract holds only for runs that return, and nothing runs a specification. Use a 'logic' function, or remove the contract; a law can state claims about '(Self.with_capacity)'
    --> tmp/fixme.yo:5:30
    --> /home/yiyiwang/.local/lib/yo/v0.2.88/std/collections/array-list.yo:223:21
```

Add one line above the `assert` that specializes `from` for `N = 2` outside it,
and the same `assert` passes `yo check` (and `yo verify` reports `outside-subset`,
not an error):

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  xs := ArrayList(i32).from([i32(1), i32(4), i32(5)]);
  _warm := ArrayList(i32).from([i32(7), i32(8)]);
  assert(!(xs == ArrayList(i32).from([i32(1), i32(4)])), "N=2 already specialized outside the assert");
});
export(main);
```

The first sighting had the shape a doc example or a test writes naturally:
mutate a list, then compare it to a literal of a different length.

```yo
mut(xs) := ArrayList(i32).from([i32(1), i32(4)]);
xs.push(i32(5));
assert(xs == ArrayList(i32).from([i32(1), i32(4), i32(5)]), "c"); // E0928
```

## Root cause

`_evaluate_assert_ghost_args` (`src/evaluator/exprs/dispatch.yo`) sets
`ctx.spec_context = SpecContext.Spec` around `evaluate_function_call` for the
whole `assert(...)` call in a verify target. `ArrayList(i32).from` has no
contract, so the predicate may call it (its body is its meaning). But when the
call is the first use of `from` at `N = 2`, the call evaluates the
specialization's BODY while `ctx.spec_context` is still `Spec`, and
`check_spec_context_call` (`src/evaluator/builtins/contracts.yo`) then holds the
body's own call to the contracted `Self.with_capacity` to the specification
rules. The error points into `std/`, at code the user did not write. When the
specialization already exists, no body is evaluated and nothing fires: the
verdict depends on evaluation order, not on the program.

The specification rules belong to the calls written in the predicate. A
callee's body that the evaluator specializes on the way is executable code of
the callee, and is evaluated with the context it would have anywhere else
(`Exec`, or the callee's own: a `logic` body is `Spec` by its own definition).

## A second sighting, not yet explained

`yo check tests/collections/array-list.test.yo` fails the same way on develop
`8f192757d` (the unmodified file; `yo test` passes on it with this branch's
six added tests, 163 of 163), at
`_al_nan_list`'s `ArrayList(f64).from([...])`, which no `assert` encloses:

```
error[E0928]: '(Self.with_capacity)' has a contract, so its body is not its meaning, and a specification cannot call it: ...
     --> tests/collections/array-list.test.yo:1853:17
     --> std/collections/array-list.yo:223:21
```

`_evaluate_assert_ghost_args` restores `ctx.spec_context` only on success
(`out := try(...)` returns early on an error), so an assert whose evaluation
fails and is recovered from would leave every later evaluation in `Spec`. That
is a candidate for this sighting; it was not confirmed. The fix's test should
cover `yo check` of that file.

## Fix (not done here)

Evaluate a callee's specialized body under the callee's own spec context
(reset `ctx.spec_context` at the specialization's body evaluation and restore
it after), and add a test in `tests/` with both programs above: before the fix
the first is E0928, after it both pass `yo check`.

## Fix

Fixed 2026-12-16 on `v0291/s2-gen` (lane v91-s2-gen, Claude Opus 5.5).

- `create_specialized_function_inline` (`src/evaluator/calls/helper.yo`) evaluates the specialized body under the
  callee's own spec context and restores the caller's after it. The context comes from `own_spec_context_of`
  (`src/evaluator/builtins/contracts.yo`): `Proof` for a lemma, `Spec` for a `logic` function, `Exec` for anything
  else. A closure keeps the context it is written in, because a closure literal inside a predicate is part of the
  specification. The call's own `check_spec_context_call` still judges the call written in the predicate.
- `_evaluate_assert_ghost_args` (`src/evaluator/exprs/dispatch.yo`) restores `ctx.spec_context` on the error path
  too, so a failed `assert` that a caller recovers from no longer leaves later evaluations in `Spec`.

The second sighting is gone as well: `yo check tests/collections/array-list.test.yo` passes. It was not established
which of the two changes removed it.

## Test

`tests/cli-cases/check-a-generic-first-specialized-inside-an-assert-is-checked-as-code`: `yo check` on a file with both
shapes, the list compared with a literal of a new length and the fresh specialization under `!(…)`. Before the fix
(a stage 1 of `ad2f6e172`) it is E0928, rc 1, a GOLDEN-DIFF. After it, `main.yo — evaluator OK`, rc 0.
