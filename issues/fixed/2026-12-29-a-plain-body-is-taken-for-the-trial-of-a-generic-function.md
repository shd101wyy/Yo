# A plain body is taken for the trial of a generic function, and no checker judges it

**Severity:** S1

A plain use after the end of a scope is accepted by both borrow checkers. v0.2.95 refuses it (E0911): this is a regression of
develop before v0.2.96. ASan: stack-use-after-scope.

## Reproducers

Each keeps a reference to a local past the block of the local.

- `tests/origins/unsound/size-of-a-c-type-in-a-body.yo` and `size-of-a-c-type-in-a-function.yo`: the body has
  `k :: size_of(time_t)`, `time_t` from `c_include`. Any function can have one.
- `tests/origins/unsound/size-of-a-c-type-beside-a-closure.yo`: the same, with the reference kept in a closure's body.
- `tests/origins/unsound/fault-in-a-body-with-an-alias-result.yo`: `f :: (fn() -> F)({ ... })` with
  `F :: Impl(Fn(y : i32) -> i32)`, and a call of `mk :: (fn(comptime(N) : usize, x : i32) -> OfSize(N))`. An instance of a
  generic function with such a result was the same.
- `tests/origins/unsound/definition-over-an-impl-parameter.yo`: a function with a parameter `&Impl(Fn() -> i32)` that nobody
  calls.

## Root cause

The definition of a generic function is evaluated once with its type variables, and again for each instance. The instances are
judged, so `_leave_trial` (`src/evaluator/yir-build/build.yo`) dropped what the tree checker said of the first. Which body is
such a trial was read off what the lowering met, and none of these is a proof:

- a constant without a value (the fault `open-constant`). `type_size :: size_of(T)` is one in a trial; the size of a C type,
  which the C compiler alone knows, is one in any body;
- a fault in a body that is not closed. A result written by an alias of an `Impl(...)` keeps no hidden type, so the body is
  open; the fault is a result type that names a compile-time parameter;
- a parameter or a local whose type names an open type.

The pass gave no verdict on the body, and the tree checker's was dropped.

## Fix (v0.2.96)

A rejection of the tree checker is dropped only where the evaluator swallows the error that it stands for, which is where
v0.2.95 did: in the trial of a generic definition (`src/evaluator/calls/function-type.yo`) and in the check of a trait's
default (`src/evaluator/types/trait.yo`). Those places say so to the record (`loan_errors_swallowed`,
`src/evaluator/loans/rejections.yo`), and a rejection in a body that began there is not recorded. `_leave_trial` drops nothing.
`tests/origins/unsound/generic-definition-nobody-calls-pos.yo` is accepted as before.

Two more ways in which a rejection could be lost are closed, without a program that shows them: of a body that is evaluated
more than once the last evaluation alone was asked, and a literal that no walk reached was asked only outside of a trial.
