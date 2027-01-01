# A named function captured by a closure in a generic body is called with the type variable's signature

**Severity:** S2. A valid program fails in the C compiler. v0.2.92 has it.

Found 2026-12-23 while testing `issues/fixed/2026-12-23-a-call-through-a-function-value-in-a-generic-body-passes-its-argument-by-the-generic-signature.md`.

## Reproducer

```yo
{ println } :: import("std/fmt");
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B));
second :: (fn(x : &Pair(i32, &i32)) -> i32)(x.b.*);
ap :: (fn(generic(T : Type, U : Type), t : &T, f : Impl(Fn(x : &T) -> U)) -> U)(f(t));
two :: (fn(generic(T : Type, U : Type), t : &T, f : Impl(Fn(x : &T) -> U)) -> U)(ap(t, { &f }(x) => f(x)));
main :: (fn() -> unit)({
  n := i32(3);
  h := Pair(i32, &i32)(a : i32(2), b : &n);
  println(two(&h, second));
});
export(main);
```

`yo check` accepts it. In C the closure in `two` calls `f` as `(int32_t (*)(void*))` and casts the pair to `void*`:

```text
error: operand of type '__yo_t_…' (aka 'struct __yo_t_…_struct') where arithmetic or pointer type is required
```

With a closure for `f` (`two(&h, x => x.b.*)`) the program works: a closure is called by its own signature.

## Root cause

A call of a function parameter is spelled from the specialization's own parameter type (`_callee_param_fn_type`, `src/codegen/exprs/other-fn-call.yo`). Inside a closure that captures the parameter, the current function is the closure, so the call falls back to the type recorded at the callee, whose `T` is unresolved. The capture's field has the erased type `void**` for the same reason.

## Fixed (closed 2026-12-31, v0.2.99)

The reproducer prints 3 through both backends: YIR's call of a captured parameter has the instance's types. Not traced to one
commit. Test: `tests/closure-parameter-binders.test.yo`.
