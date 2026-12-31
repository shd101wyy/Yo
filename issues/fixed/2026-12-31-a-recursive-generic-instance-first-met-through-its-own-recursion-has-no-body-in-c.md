# A recursive generic instance that codegen first meets through its own recursion has no body in C

**Severity:** S2: a valid program passes `yo check` and its C does not compile. `--backend llvm` refuses it (E1510).

- Found 2026-12-31, by the tests of the S1
  `issues/fixed/2026-11-27-a-generic-method-called-inside-a-generic-impl-reuses-one-instantiations-specialization.md`. The
  compiler before that repair fails in the same way on free functions.

## Reproducer

```yo
{ println } :: import("std/fmt");
Name :: trait(name : (fn(self : &Self) -> i32));
impl(i32, Name(name : (self -> i32(32))));
impl(u8, Name(name : (self -> i32(8))));
impl(f64, Name(name : (self -> i32(10))));
show :: (fn(generic(T : Type), v : T, n : i32, where(T <: Name)) -> i32)(
  cond((n == i32(0)) => v.name(), (n == i32(1)) => at_u8(v), true => first(v))
);
at_u8 :: (fn(generic(T : Type), v : T, where(T <: Name)) -> i32)(show(u8(1), i32(0)) + v.name());
first :: (fn(generic(T : Type), v : T, where(T <: Name)) -> i32)(second(v));
second :: (fn(generic(T : Type), v : T, where(T <: Name)) -> i32)(show(f64(1), i32(0)) + v.name());
main :: (fn() -> unit)({
  println(show(i32(5), i32(2)));
});
export(main);
```

```text
error: use of undeclared identifier '_u63_'
```

Right: `42`.

## Root cause

A call that reaches an instance whose body is under evaluation holds a function value with the instance's id and no body
(`_build_forward_ref_funcval`, `src/evaluator/calls/helper.yo`). Codegen registers the first value that it meets of an id, and walks its body for
the functions to emit. Here the check of `second` makes `show` at `f64` first, and `second` at `u8`, made inside it, calls it by such a value. From `main`
the walk meets that value before any other of `show` at `f64`. The functions that only the body of `show` at `f64` calls were never
collected.

## Fix

The evaluator notes an instance that is called while it is made, and its whole value once it is made (`note_instance_in_recursion`,
`note_instance_made`, `src/function-value.yo`). Codegen reads that value where it registers a function and where it walks a body
(`whole_function_of`).

## Test

`tests/generic-recursion.test.yo`: free functions and methods that reach each other at three types.
