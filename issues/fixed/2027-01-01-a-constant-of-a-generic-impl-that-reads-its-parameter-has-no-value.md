# A constant of a generic impl that reads its parameter has no value, and an assertion over it passes

**Severity:** S1: `comptime_assert` of a false condition is accepted without a word. A read at run time is an internal compiler error.

**Fixed:** v0.2.100, with `tests/generic-impl-constants.test.yo`.

**Found:** 2027-01-01. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
H :: trait(WIDE : bool);
P1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : T));
impl(generic(T : Type), P1(T), H(WIDE : (size_of(T) > usize(4))));
main :: (fn() -> unit)({
  comptime_assert(P1(i32).WIDE);
  println("ok");
});
export(main);
```

It compiles and prints `ok`: `size_of(i32)` is 4, so the condition is false. `` println(`${P1(i32).WIDE}`) `` gives

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main
```

A constant over a number was refused: `SIZE : N` for `generic(N : usize)` read as a type (E0610 `No method "to_string" on N`), and `SIZE : (N * usize(2))` was E0610 `No matching call found for operator "*" with receiver type "Type"`.

## Root cause

The members of a generic impl are evaluated once, with the parameters open. A function gets them when it is called, but a constant kept the value of that one evaluation, which is unknown when it reads a parameter. Each read of the constant was unknown too, and `comptime_assert` drops a condition that is unknown and reads no run-time value.

## Repair

Such a constant is kept as a compile-time function without parameters (`src/evaluator/values/impl-constant.yo`), and a read runs it with the parameters of the type it is read from.

A constant without a trait takes its type from its expression, so `WIDTH : (N * usize(2))` in an impl that names no trait is still refused (E0610); `WIDTH : N` works.
