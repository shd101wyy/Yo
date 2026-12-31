# A recursive call's `Impl(Iterator)` result has no methods in the function's own body

**Severity:** S3 — a function returning `Impl(Iterator(Item := T))` whose body is not a `gen` cannot call a method on its own recursive call's result (E0610). Until 2026-12-11 (G-2) it also blocked every recursive generator; a `gen` body's recursive call is typed now (below), so what remains is a recursion through a hand-written or std iterator, which has the explicit-stack and box-of-`Dyn` workarounds.

## Symptom

`issues/repros/recursive-call-impl-iterator-result-has-no-methods.yo` (no
generators; the G-1b tree's stage 1):

```yo ignore
nums :: (fn(n : i32) -> Impl(Iterator(Item := i32)))({
  c := cond((n <= i32(0)) => usize(0), true => nums(n - i32(1)).count());
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(c));
  xs.into_iter()
});
```

```text
error[E0610]: No method "count" on Impl(Iterator): the type has no field or method with that name.
Receiver slot types probed: Impl(Iterator), &Impl(Iterator), &mut Impl(Iterator), &&Impl(Iterator).
  --> recimpl.yo:3:64
```

`for(nums(n - i32(1)), v => ...)` in the same body fails the same way
(`No method "into_iter" on Impl(Iterator)`). Outside the body, `nums(3).count()`
type-checks.

## Root cause (not yet traced)

Inside its own body the call's type is the function's declared result: a
`SomeT` named `Impl`, bounded by `Iterator(Item := i32)`, with no resolution
yet (the body is what resolves it). Method lookup on that `SomeT` finds
nothing: the lookup that reads a `SomeT`'s trait bounds serves a generic
parameter (`where(I <: Iterator(...))`), and a written `Impl` with no
resolution falls through. The printed type has also lost its `Item := i32`.

## Blocked (until G-2)

`tests/generators/corpus/` rows `gen-direct-recursion-unboxed`,
`gen-mutual-recursion-unboxed` (G12, E0944) and `gen-recursion-not-across-yield`
(G12's positive control), the E0944 registry example's bad half and §9.2's
boxed-recursion row. G-2 unblocked all of them (below).

## Narrowed by G-2 (2026-12-11)

A function whose result is a `gen` expression types a recursive call inside
that body as the generator the body is building: the generator's type is made
at the first such call (`recursive_gen_result`, `src/evaluator/builtins/gen.yo`,
reached from `_evaluate_funcval_runtime_call` when the callee's body has no
type yet) and keeps its identity once the body is evaluated. G12's detection
(E0944) and its box repair, the corpus rows above and the E0944 registry
example run on it; `tests/generators.test.yo` has the boxed, the mutual and the
consumed-between-yields recursions.

A body that is not a `gen` has no type to give the call before the body is
evaluated: its hidden type is whatever the body's tail turns out to be. Typing
the call by its bound (`Impl(Iterator(Item := i32))` used through `Iterator`
alone, as Rust types a defining scope's opaque type) needs codegen to lower the
call's unresolved `Impl` to the function's emitted result type, as AFA does for
a boxed recursive `io.async` call (`_start_operand_c_type`).

## Fix

Open for non-`gen` bodies. The regression test is the reproducer, which
type-checks once fixed.

## The `Impl(Fn(...))` call (2026-12-12)

Calling a recursive call's closure in the function's own body fails the same
way at codegen, after `check` passes:

```yo
{ println } :: import("std/fmt");
mk :: (fn(n : i64) -> Impl(Fn(x : i64) -> i64))(
  cond(
    (n == i64(0)) => Impl(Fn(x : i64) -> i64)(x),
    true => {
      v := mk(n - i64(1))(i64(1));
      println(`${v}`);
      mk(n - i64(1))
    }
  )
);
main :: (fn() -> unit)({
  f := mk(i64(2));
  println(`${f(i64(10))}`);
});
export(main);
```

The call dispatches on the unresolved SomeT, so it is emitted as a call
through a function pointer cast of the closure struct (`operand of type
'__yo_t_…' where arithmetic or pointer type is required`). The fix of
[`2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c`](fixed/2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c.md)
gave the recursive call's temp the callee's emitted type, which is all a
returned call needs; a call or method on the value needs the hidden type in
the evaluator, which is this issue.

Since v0.2.98 this program compiles and prints 1, 1, 1 and 10: the new printer calls the closure of the recursive call by its hidden
type. The methods of an `Impl(Iterator)` result (E0610) are what is open here.
