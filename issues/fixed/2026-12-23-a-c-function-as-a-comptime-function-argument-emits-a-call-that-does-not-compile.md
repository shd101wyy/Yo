# A C function passed as a `comptime` function parameter emits a call with too few arguments

**Severity:** S2 — an accepted program fails in the C compiler; a wrapper function works around it

**Found**: 2026-12-23, writing `tests/asm-operands.test.yo` (x86_64 Linux, the compiler of `v0293/train-b`).

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
extern("c", labs : (fn(x : i64) -> i64));
apply :: (fn(comptime(f) : (fn(x : i64) -> i64), x : i64) -> i64)(unsafe(f(x)));
main :: (fn() -> unit)({
  println(&apply(labs, i64(-41)));
});
export(main);
```

`yo check` accepts it. The C compiler does not:

```
error: passing argument 1 of ‘yo_id_10422771465138329138000000’ makes pointer from integer without a cast [-Wint-conversion]
error: too few arguments to function ‘yo_id_10422771465138329138000000’
```

With a Yo function in place of `labs` the call is specialized and runs.

**Cause** (read from the emitted C, not traced in the evaluator): the call names
the unspecialized `apply`, which still has the parameter `f`, and leaves out the
compile-time argument. The value of an `extern` function is an `UnknownVal`
(`src/evaluator/exprs/extern.yo`, `create_unknown_val_with_name`), not a
`FuncVal`, so no specialization is likely made for it.

## Test

The program above beside the same call with a Yo function, in
`tests/basic.test.yo`.

## Fixed (closed 2026-12-31, v0.2.99)

A C function's name is a function value only inside `unsafe(...)` now (E1001), and `apply(unsafe(labs), i64(-41))` prints 41 through
both backends. Not traced to one commit. Test: `tests/c-function-value.test.yo`.
