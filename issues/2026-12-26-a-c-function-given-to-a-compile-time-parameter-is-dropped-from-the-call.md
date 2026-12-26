# A C function given to a compile-time parameter is dropped from the call but not from the function

**Severity:** S2 — a correct program fails in the C compiler

Found 2026-12-26 while testing
`issues/fixed/2026-12-25-a-safe-file-calls-a-c-function-by-passing-it-as-a-function-value.md`. Reproduced with the released
v0.2.94, there without the `unsafe(...)`.

```yo
{ println } :: import("std/fmt");
C :: c_include("<ctype.h>", toupper : (fn(c : i32) -> i32));
F :: (fn(c : i32) -> i32);
apply :: (fn(comptime(f) : F, n : i32) -> i32)(f(n));
main :: (fn() -> unit)({
  println(apply(unsafe(C.toupper), i32(97)));
});
export(main);
```

```
error: too few arguments to function call, expected 2, have 1
yo: error: compile: C compiler failed (exit 1)
```

The function is emitted with both parameters, `int32_t apply(int32_t (*f)(int32_t c), int32_t n)`, and the call with one,
`apply(97)`. With a Yo function in place of `C.toupper` the program prints `65`.

## Cause

Not yet traced to a line. A C function's compile-time value is an `UnknownVal` of its type and a Yo function's is a
`FuncVal`; the call leaves out the argument of a `comptime(...)` parameter in both cases, while only the second one gets an
instance of `apply` without that parameter.
