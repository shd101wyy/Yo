# A `c_include` function used as a value is called through a pointer of its declared type, so a widened result is garbage

**Severity:** S2 — a wrong value with no diagnostic, from a declaration that is correct for a direct call.

- Filed: 2026-12-24 by the E0638 lane (VERDICTS-121 Q4).
- Status: fixed (v0.2.96). Reproduced on `yo 0.2.92` (a stage 1 of develop near `da69739ee6`), clang 21, x86_64 Linux, at `-O0` and `--optimize 2`.

## Reproducer

`neg.h`:

```c
__attribute__((noinline)) static int neg(int x) { return -x; }
```

`main.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ neg } :: c_include("\"neg.h\"", neg : (fn(x : int) -> i64));
ap :: (fn(f : (fn(x : int) -> i64), x : int) -> i64)(f(x));
main :: (fn() -> unit)({
  r := ap(neg, int(5));
  println(&r);
  d := unsafe(neg(int(5)));
  println(&d);
});
export(main);
```

`yo compile main.yo -I . -o main && ./main` prints

```text
4294967291
-5
```

The direct call is right; the call through the function value reads 64 bits of a 32-bit result.

## Root cause

A widening declaration (`-> i64` for a C `int`) is accepted by design: at a direct call C converts the result, and the header checker (E0638) checks the declaration in the same call form. A function used as a value is emitted as `(void*)(neg)` and called through `int64_t (*)(int)`, so no conversion happens and the call has undefined behavior (C11 6.5.2.2p9). The same holds for any declared parameter or result type that is not the header's own.

## Fix direction

The value of a `c_include` function is a `static inline` thunk with the declared types that calls the header's function, as `__yo_fnval_thunk_<fn>` is for an async function (`fn_value_c_name`, `src/codegen/functions/declarations.yo`).

## Test

Lands with the fix: the reproducer, in `tests/`, printing `-5` twice.

## Fix (2026-12-28)

The value of a `c_include` or `extern("c")` function is
`_Generic((name), <declared pointer type>: (name), default: __yo_fnval_thunk_name)`: the name itself where the
header's type is the declared one, else a thunk with the declared types that calls it as a direct call does
(`_c_function_value`, `src/codegen/functions/declarations.yo`). The `_Generic` also keeps a C macro that is a pointer
value (`SIG_IGN`, declared as a function) as it was. A variadic function keeps its name: a thunk cannot pass its
arguments on.

Test: `tests/c-function-value.test.yo`, "a C function with a widened result is converted through its value".
