# A future that captures a function parameter filled by a named fn calls the function's code as data

**Severity:** S1 (fixed 2026-12-28): a crash in safe code. In develop from #2829 on, in no release.

## Reproducer

```yo
inc :: (fn(x : i32) -> i32)(x + i32(1));
w :: (fn(f : &Impl(Fn(x : i32) -> i32), io : Io) -> Impl(Future(i32)))(
  io.async((e : Io) => f(i32(5)))
);
main :: (fn(io : Io) -> unit)({
  _r := io.await(w(inc, io));
});
export(main);
```

SIGSEGV in the future's body. `tests/impl-method-closure-param-future-return.test.yo` crashed in three of its five
tests. A `->` literal is the same as a named fn; a `=>` closure, which is a record, worked.

## Root cause

Two places decided how a `&T` parameter reaches C, and differed for one kind of argument.

- The prototype and the call ask `fn_abi_param_is_ptr`: a `&` slot over a function takes the function pointer itself,
  by value (`_fn_pointee`).
- The binding asks `fn_param_is_ptr_borrow`, which had no such case. #2829 made it say "pointer" for every `&T`
  parameter of a function that returns a future, so `f` was bound as a pointer to a function pointer.

The capture `&(*f)` was then the address of the function's code, and the body loaded a function pointer from there.
A direct call hid it: in C `(*f)(x)` and `f(x)` are the same call.

## Fix

`fn_param_is_ptr_borrow` says no for a function pointee, and `bind_parameter` asks the same (`pointee_is_function`) of
the type the parameter binds, since the generic slot `&Impl(Fn(...))` does not say which argument fills it. The future
keeps its own copy of the function pointer, as it did before #2829.

## Test

`tests/impl-method-closure-param-future-return.test.yo`: "a future captures a function parameter: a named fn, a `->`
literal, a closure, a local".
