# `__yo_str_len` and `__yo_str_ptr` of a field do not compile as C

**Severity:** S3 — a right program is refused by the C compiler; both are raw operations that std wraps, and `it.name.len()` compiles

**Status:** fixed (v0.2.96)

**Found**: 2026-12-25, x86_64 Linux, a compiler of develop `ca5ff5db39`, while writing `tests/llvm/values.yo`.

```yo
{ println } :: import("std/fmt");
Named :: struct(name : &(str, static), n : i32);
main :: (fn() -> unit)({
  it := Named(name : "first", n : i32(3));
  println(unsafe(__yo_str_len(it.name)));
});
export(main);
```

`yo check` passes and `yo compile` ends in clang:

```
tmp/fixme.c:2509:55: error: indirection requires pointer operand ('__yo_str' invalid)
```

`__yo_str_ptr(it.name)` fails the same way. With `name := it.name;` before it and `name` as the argument, both compile.

**Cause**: the argument is printed as `(*it.name)`, a read through a thin
reference, but a `&str` is the fat pointer `__yo_str` itself, whose `.len` and
`.ptr` the two builtins read (`src/codegen/exprs/inline-fns.yo`,
`BF_YO_STR_LEN`, `BF_YO_STR_PTR`). Which step adds the `*` to a field and not to
a variable is not looked into.

## Fix (2026-12-27)

A reference field reads as the place it refers to, `(*it.name)`, and an inline builtin's arguments were written as
they read (`_generate_inline_call`, `src/codegen/exprs/generation.yo`). A call's argument folds that back to the fat
pair for a `&str` parameter; the builtin path does the same now (`unsized_lend_pair_code`).

Test: `tests/str.test.yo`, "the str builtins take a reference field".
