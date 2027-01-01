# The loan-facts pass reads the move of a copyable closure as a copy

**Severity:** S3: the pass alone accepts a program that the language's rule refuses. No memory is misused: the closure's
bytes stay where they were, and the ten programs of the kind run clean under AddressSanitizer. No user can reach it while
both checkers must accept.

**Found:** 2026-12-31, by a matrix of 149 programs that hide a value in a closure and use it later: ten of them.

## Reproducer

`tests/origins/unsound/closure-moved-while-lent.yo`:

```yo ignore
  (k : Impl(Fn() -> i32)) = (() => i32(1));
  a := by_ref(&k);
  eat(k);
  println(a());
```

The tree checker says E0911 at `eat(k)`: `k` is moved while `a` borrows it. `YO_BORROW_FACTS=pass yo check` accepts it.

## Cause

A closure always moves into a by-value parameter, also one whose captures are all `Copy`: a later use of `k` is E0901,
which the evaluator says and both checkers keep. The builder of the lowered body asks the type alone
(`type_requires_explicit_copy`, for example in `_take`, `src/evaluator/yir-build/bindings.yo`), which is false for the
record of such a closure, and writes `call eat(copy _2)`. A copy of a lent place is a read, and allowed.

## Fix

The operand of a closure in a local that a by-value parameter takes is a `Move` in the lowered body (`_taken_by_value`,
`src/evaluator/yir-build/calls.yo`), by the evaluator's own test of the type (`is_callable_value_type`). A binding is no such
place: `b := k` copies a closure whose captures are all `Copy`, and `k` stays usable.

Tests: `tests/origins/unsound/closure-moved-while-lent.yo` and `closure-moved-while-lent-pos.yo`.
