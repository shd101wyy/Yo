# An argument is not compared with a parameter's type over a compile-time number

**Severity:** S2: `yo check` accepts an invalid program, and a build of it is an internal compiler error.

**Found:** 2027-01-01. v0.2.97 has it too: its C compiler refuses the program.

```yo
{ println } :: import("std/fmt");
f :: (fn(comptime(N) : usize, a : Array(u8, N)) -> usize)(a.len());
main :: (fn() -> unit)({
  println(`${f(usize(3), [u8(1), u8(2)])}`);
});
export(main);
```

`yo check` says OK, and `yo compile`:

```text
error[E1301]: internal compiler error: there is no C for the function __yo_user_main: unlowered: refused
```

The same holds for `q : Quantity(N)`, a type constructor over the number, which took an `i32`.

## Workaround

None is needed for a right program: only a wrong argument is concerned, and a build refuses it.

## Root cause

The arguments of a call are compared with the parameters' types after the call's type variables have their types
(`_fv_check_arguments`, `src/evaluator/calls/function.yo`). A type over `N` was not read again with the number that the call
gives, and a type that is still open takes every argument.
