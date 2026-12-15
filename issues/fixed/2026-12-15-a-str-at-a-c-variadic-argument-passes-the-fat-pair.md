# A string literal or a `&str` at a C variadic argument passes the `__yo_str` pair

**Severity:** S2. A program that checks and compiles prints the wrong thing with no diagnostic: C's `...` reads one
C value per conversion, so a `%s` reads the pair's pointer and the next conversion reads its length.

- Filed: 2026-12-15 by lane v90-cgen-s2, split out of
  [`2026-12-12-a-string-literal-passed-to-a-char-pointer-parameter-emits-c-that-does-not-compile.md`](2026-12-12-a-string-literal-passed-to-a-char-pointer-parameter-emits-c-that-does-not-compile.md),
  which noted the `cond(...)` form; reproduced with a stage 1 of develop `239c917dc` (`yo-base`).
- Status: fixed 2026-12-15 by lane v90-cgen-s2 (branch `v0290/cgen-s2`).

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ fprintf, stderr } :: import("std/libc/stdio");
main :: (fn() -> unit)({
  s := "word";
  n := usize(7);
  _ := unsafe(fprintf(stderr, "[%s] %zu\n", "lit", n));
  _ := unsafe(fprintf(stderr, "[%s] %zu\n", s, n));
});
export(main);
```

```text
$ yo compile main.yo -o main && ./main
[lit] 3
[word] 4
```

The `%zu` prints the string's length, not `n`. The C passes `(__yo_str){ .ptr = (const uint8_t*)"lit", .len = 3 }`
(and the `__yo_str` local `s`) in the variadic slot. A literal at a declared `*char` parameter (the format) was the C
string already.

## Root cause

An extern's variadic slots have no declared type. Step 7b of `try_to_call_function_with_arguments`
(`src/evaluator/calls/helper.yo`) evaluates each extra argument with no expected type and records it as a runtime
argument, checking only that it is not `unit`. A literal stays `comptime_str`, which codegen renders as the
`__yo_str` pair; a `&str` value is the pair already. Nothing lowered the literal to the C string or rejected the pair.

## Fix

In the same step, for an extern callee: a `comptime_str` argument records `*char` as its converted runtime type, so
`generate_atom` renders the C string (a literal is static and NUL-terminated); a reference to an unsized place
(`&str`, `&[T]`, `&Dyn(T)`) is an error that names the C string to pass instead (`s.to_cstr().ptr().unwrap()`, or the
length and pointer for `%.*s`). No call in `std/`, `src/` or `tests/` passed either form.

## Test

`tests/extern-unsafe-wrap.test.yo`, "a string literal at a C variadic argument is the C string": `snprintf` with a
literal before a `%zu` reads the number (the buffer holds `lit 7|`), and a `&str` value is the new error. Before the
fix it failed (the `&str` call compiled, so the expected error did not fire), and the reproducer above shows the
misread length; it passes after.
