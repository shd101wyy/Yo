# A parameter built over the callee's type variable accepts an argument of any type

**Severity:** S1: `yo check` accepts a type error and the program runs. A `Feet(i32)` passed at `m : &Meters(A)` compiles and
prints `3 metres`. A call to a function with a compile-time result compared no argument with its parameter at all.

- Filed: 2026-12-25, found by the YIR validator (rule V4) on a review program of the loans lane that passes a
  `&Array(&i32, 1)` at a `&[A]` parameter. Fixed the same day (v0.2.94).

## Reproducer

```yo
{ println } :: import("std/fmt");
Meters :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
Feet :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
length :: (fn(generic(A : Type), m : &Meters(A), scale : A) -> A)(m.v);
main :: (fn() -> unit)({
  f := Feet(i32)(v : i32(3));
  println(`${length(&f, i32(1))} metres`);
});
export(main);
```

v0.2.93 compiles it, and it prints `3 metres`. Now:

```text
error[E0601]: Cannot unify incompatible types:
Expected: "Meters(i32)"
Given: "Feet(i32)"
```

## The family (v0.2.93)

Each callee is `fn(generic(A : Type), b : <the parameter>, …) -> usize`; every row is E0601 at the argument now.

| The parameter | The argument | Verdict |
| --- | --- | --- |
| `&Meters(A)`, with `scale : A` at an `i32` | `&Feet(i32)` | accepted, runs |
| `&Meters(A)` | `&i32` | accepted by `check` |
| `Option(A)` and `&Option(A)` | `i32` and `&i32` | accepted by `check` |
| `&Array(A, usize(2))` | `&i32` | accepted by `check` |
| `&[A]`, a body that does not read `b` | `&i32` | accepted, runs |
| `&[A]`, a body that calls `b.len()` | `&Array(i32, 3)` | accepted by `check`, then invalid C |
| `&Option(A)`, a body that matches on `b` | `&i32` | E0609, inside the callee |
| `&[A]`, a body that calls `b.len()` | `&i32` | E0610, inside the callee |

Four wider forms of the same hole:

- a type passed as a value, `f0 :: (fn(comptime(A) : Type, m : A) -> usize)(…)`: `f0(i32, true)` was accepted;
- a compile-time result, generic or not, `f0 :: (fn(comptime(x) : usize) -> comptime(usize))(x)`: `f0(true)` compiled and was `1`;
- an argument read before its binder was solved, on the method path too: `h.get(.Some("x"), i32(1))` at `x : Option(A), s : A`,
  a phantom `Tag(bool)` at `Tag(A)`, an iterator of `bool` at `Impl(Iterator(Item := A))`.
- an associated type, on the method path: `k.put(Option(bool).Some(true))` at `x : Option(C.Elem)` where `C.Elem` is `i32`.

And one of the same skip outside a call: an `impl` whose own value binder has another type than the constructor's parameter,
`impl(generic(T : Type, B : bool), Grid(T, B), …)` where `Grid` takes a `usize`, was accepted.

## Root cause

A call through a function value (a free function, a static `T.f(…)`, a closure) is evaluated by the inline `FuncVal` arm of
`src/evaluator/calls/function.yo`, which does not use the method path's
`check_if_function_parameter_matches_argument` (`calls/helper.yo`). There:

1. `_funcval_try_synthesize_param`, the inference of the binders, drops the unifier's error on purpose (it is one of several
   sources of a binding). The unifier does reject `&Meters(A)` against `&Feet(i32)`; the call only learned that `A` was not
   bound by this argument.
2. The argument check in `_evaluate_funcval_runtime_call` skipped every parameter whose DECLARED type holds a type variable
   (`_ac_p_generic`), with the note that such a slot is "bound by synthesis elsewhere". Nothing compared the argument with
   the type once the variable had one.
3. That check sat in the branch for a run-time result, so a call with a `comptime(…)` result never reached it.

The method path keeps the unifier's error and re-reads the parameter's type after it, but takes the arguments one by one: an
argument read before a later one solves its binder was compared with an open type variable, which accepts every type.

## Fix

- `_fv_solve_parameter_type` gives each parameter's type with the call's binders in it: by substitution, and by evaluating the
  parameter's type expression where substitution leaves something open (an associated type, a constructor binder, a length
  inside a nominal type, an `Impl(…)` bound, a phantom argument inside another type).
- `_fv_check_arguments` judges every supplied argument at that type by the check a non-generic parameter had, before the call
  splits into the compile-time and the run-time branch. A type that stays open must unify with the argument.
- `_check_arguments_at_solved_types` does the same at the end of the method path for an argument whose own turn came before
  its binder was solved.
- An array constant of untyped elements (`_OK :: [1, 2]`) becomes a constant of the solved array type, as it does at a written
  one: E1102 when an element does not fit.
- An `Impl(Fn(…))` slot keeps its own rule (`function_value_slot_mismatch`); a refinement of a function's parameter or result is
  erased in the direction the flow rule erases it for a value (`_flow_erased`, `types/compatibility.yo`).
- An impl's value binder (`N : usize`) is a value of the type it declares (`_fv_value_binder_type`). The table of those types
  (`_some_binder_kinds`, `types/creators.yo`) was keyed by name and frame level, so an impl's `B : bool` could speak for a
  `B : Type` of another signature read meanwhile; it is keyed by the type variable's id.
- A type passed at a type's parameter keeps its own rule: `Type` takes a trait, and an unsized type is E0619.
- Every "Cannot unify incompatible …" message of the unifier has the code E0601; some had none.
- `settle_open_argument`: a variant shorthand read at an open type (`.Some("x")`) has its payloads judged at the solved type
  and takes that type. One that nothing solves (`f0(.None)`) is E0613; its emitted C did not compile.

The rule the tests hold: a call of a generic function has the verdict of the same call of the function with its binder
written out.

## Test

`tests/argument-at-a-solved-parameter-type.test.yo` calls every row six ways (a later argument solving the binder, the
parameter alone, the type passed as a value, a static function, a method, and the hand-written non-generic twin);
`tests/cli-cases/an-argument-of-another-type-at-a-generic-parameter-is-e0601` holds the code and the position.
A function value of another signature at an `Impl(Fn(…))` slot is a bug of its own:
`issues/fixed/2026-12-25-a-function-value-of-another-signature-fills-an-impl-fn-or-dyn-fn-slot.md`.
