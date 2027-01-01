# A constant of a generic impl that reads its parameter has no value, and an assertion over it passes

**Severity:** S1: `comptime_assert` of a false condition is accepted without a word. A read at run time is an internal compiler error.

**Found:** 2027-01-01. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
H :: trait(SIZE : usize);
P1 :: (fn(comptime(T) : Type) -> comptime(Type))(struct(c : T));
impl(generic(T : Type), P1(T), H(SIZE : size_of(T)));
main :: (fn() -> unit)({
  comptime_assert(P1(i32).SIZE == usize(99));
  println("ok");
});
export(main);
```

It compiles and prints `ok`: `size_of(i32)` is 4, so the condition is false. An expression over
the parameter, `WIDE : (size_of(T) > usize(4))`, is E1111. `` println(`${P1(i32).SIZE}`) `` gives

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main
```

A constant over a number was refused: `SIZE : N` for `generic(N : usize)` read as a type (E0610 `No method "to_string" on N`), and `SIZE : (N * usize(2))` was E0610 `No matching call found for operator "*" with receiver type "Type"`.

## Workaround

Write a function, `size : (fn() -> usize)(size_of(T))`, and check it with `assert` of
`std/assert` when the program runs. A `comptime_assert` over that function checks nothing
either (`2027-01-01-a-comptime-assert-over-an-associated-function-checks-nothing.md`).

## Root cause

The members of a generic impl are evaluated once, with the parameters open. A function gets them when it is called, but a constant kept the value of that one evaluation, which is unknown when it reads a parameter. Each read of the constant was unknown too, and `comptime_assert` drops a condition that is unknown and reads no run-time value.
