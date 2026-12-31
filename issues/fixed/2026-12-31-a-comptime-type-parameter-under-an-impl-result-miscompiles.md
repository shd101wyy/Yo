# A call of a function with `comptime(T) : Type` and an `Impl(...)` result is miscompiled

**Severity:** S2: a program `yo check` accepts does not compile.

**Still there** (2026-12-31, yo-b1d, C backend and `--backend llvm`). The first program is E1301, the second invalid C (LLVM: E1510); with `(v : i32) =` the first prints 5.

## Reproducer

An internal compiler error:

```yo
{ println } :: import("std/fmt");
_f :: (fn(comptime(T) : Type, v : T, io : Io) -> Impl(Future(T)))(io.async({ v }(_io : Io) => v));
main :: (fn(io : Io) -> unit)({
  v := io.await(_f(i32, i32(5), io));
  println(&v);
});
export(main);
```

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body
```

With `(v : i32) =` in place of `v :=` it prints 5.

Invalid C:

```yo
{ println } :: import("std/fmt");
_f :: (fn(comptime(T) : Type, v : T) -> Impl(Fn() -> T))({ v }() => v);
main :: (fn() -> unit)({
  g := _f(i32, i32(5));
  x := g();
  println(&x);
});
export(main);
```

```text
error: returning 'struct ...' from a function with incompatible result type 'void *'
```

With `generic(T : Type)` both compile and print 5.

## Cause (traced in part)

See
[`a-comptime-type-parameter-under-a-future-result-is-e0604`](2026-12-28-a-comptime-type-parameter-under-a-future-result-is-e0604.md).
The `Fn` program compiled and printed 5 in a trial that added the `comptime` type parameters to the substitution of the
wrapper's carriers where `src/evaluator/calls/helper.yo` mints the specialization. That change is not in the tree.

## Fixed (2026-12-31, v0.2.99)

An `Impl(...)` result is one type variable whose traits mention `T`, and two places filled those with the call's `generic(...)`
binders only: the result of the instance (`create_specialized_function_inline`, `src/evaluator/calls/helper.yo`) and the type of the
call (`_evaluate_funcval_runtime_call`, `src/evaluator/calls/function.yo`). Both take the `comptime(T) : Type` parameters with their
arguments too. The second also computed the right type again from the signature and dropped it, since it knew no binder of the
function to look for in it.

Test: `tests/comptime-type-impl-result.test.yo`.
