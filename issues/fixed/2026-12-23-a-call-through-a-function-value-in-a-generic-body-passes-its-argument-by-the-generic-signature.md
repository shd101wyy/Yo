# A call through a function value in a generic body passes its argument by the generic signature

**Severity:** S1. Two of the shapes below compile and read a pointer as a value at run time (SIGSEGV); the others fail in the C compiler. v0.2.92 has them.

Found 2026-12-23 while the fix for `issues/fixed/2026-12-22-a-generic-reference-parameter-over-a-reference-instance-is-lent-one-pointer-too-many.md` was under review: it corrected the parameter's side, and the shapes that had worked because both sides were wrong stopped compiling.

## Reproducer

```yo
{ println } :: import("std/fmt");
Pair :: (fn(comptime(A) : Type, comptime(B) : Type) -> comptime(Type))(struct(a : A, b : B));
second :: (fn(x : &Pair(i32, &i32)) -> i32)(x.b.*);
ap :: (fn(generic(T : Type, U : Type), t : &T, f : (fn(x : &T) -> U)) -> U)(f(t));
main :: (fn() -> unit)({
  n := i32(3);
  h := Pair(i32, &i32)(a : i32(2), b : &n);
  println(ap(&h, second));
});
export(main);
```

It must print 3. The compiler of develop 55b0a4d47e builds it, and it crashes (rc 139). The C passes `&(t)`, the address of the pointer.

With `yo check` clean, on the same compiler:

| Shape, at `T := Pair(i32, &i32)` | Before |
| --- | --- |
| `f : (fn(x : &T) -> U)`, a function passed by its type | SIGSEGV |
| `f : Impl(Fn(x : &T) -> U)` passed on to another generic function | SIGSEGV |
| `f : Impl(Fn(x : &T) -> U)` given a named function | C error |
| `f(&t)` with `t : T` | C error |
| `f(x)` over the elements of an `ArrayList(&i32)` | C error |
| `f` called from a closure the function passes on | C error |
| `f : Impl(Fn(x : &T) -> T)` | C error |
| `f(t)` beside another generic call `g(t)` | C error |

`f(t)` alone with a closure literal worked: the call passed a copy, and the body read its parameter as one.

## Root cause

`fn_abi_param_is_ptr` says from a signature which `&T` parameters are pointers in C. A `&T` parameter is one when a type in the signature holds a reference, among other cases. A bare type variable holds none, so the generic signature says "by value" and the instance's may say "pointer". `generate_other_function_call` (`src/codegen/exprs/other-fn-call.yo`) asked it of the callee expression's type, which inside a generic body is still `Fn(x : &T) -> U`, although the closure or the function parameter was emitted with the instance's signature.

## Fix

A call through a value reads the pointer flags and the slots its arguments are lent at from the signature its callee was emitted with (`_emitted_callee_type`): the closure's own for a static dispatch, the current specialization's parameter type for a function parameter. How a slot takes what is lent (the fat pair, the address of a place that holds a reference, the address of another place) is one function, `slot_takes` (`src/types/utils.yo`), which the lend of a constant and the specialization's pointer marks ask too.

Tests: `tests/generic-callback-reference-param.test.yo`, every shape above and `FnMut`, `FnOnce`, `Dyn(Fn)`, a method and a field, on `Pair(i32, &i32)` and on a struct that owns a `String`.
