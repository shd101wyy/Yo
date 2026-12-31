# The loan-facts pass has no verdict on four kinds of right bodies

**Severity:** S3 (nobody saw it: the tree checker judged the bodies)

**Found:** 2026-12-31, when `YO_BORROW_FACTS=pass` began to report a body without a verdict as an error instead of
passing over it.
**Fixed:** in the pull request that adds this file.

## Reproducers

1. `tests/generic-instantiation-compat.test.yo:180`, a recursion whose value binder grows:

   ```yo ignore
   up :: (fn(generic(N : usize), acc : usize) -> usize)(
     cond((acc == usize(0)) => N, true => up(generic(N + usize(1)), acc - usize(1)))
   );
   ```

   `no verdict on this body (pass=skip:unlowered)`. In the definition-time trial `N` has no value, so `N + usize(1)`
   is an unknown of run time, and the instance made of it had a binder that holds such a one. The lowering took the read
   of `N` for a variable of an enclosing body. A binder now holds an unknown of compile time there, as in the trial
   itself, and the instance is a trial that is not lowered (`evaluate_written_type_args`).

2. `tests/iterator-combinators.test.yo`, `my_range(…).map(square).count()` with `square` a named function:
   ``s3: two types of different shapes: `A` and `i32` differ``. `next` of `IterMap(I, B, F)` is called with
   `where(I <: Iterator(Item := A), F <: (FnMut(item : A) -> B))`, and no slot of it has `A`. A closure's own signature is
   written over that `A`; a named function's has `i32`. The function that is given now says what such a variable is
   (`_calls_by_bound`, `src/evaluator/loans/relate.yo`).

3. `tests/impl-fn-field-rejection.test.yo:82`, a closure written with its type, `ClosureType({ … })`:
   [`2026-12-31-a-closure-written-with-its-type-leaks-its-arguments`](2026-12-31-a-closure-written-with-its-type-leaks-its-arguments.md).

4. `tests/recursive-enum.test.yo:410`, a generic function over an origin whose instance calls itself (`_rec_end(next)`): the call named
   the definition, the body belongs to an instance, and the two were not seen as one function, so the origins of the
   callee's signature had no names here ("the origin a is not in scope"). An instance that calls itself is now one of its
   definition's (`_enter_function` and `_call_self`, `src/evaluator/yir-build/calls.yo`).

The four test files pass with the pass alone.
