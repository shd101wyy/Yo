# `try` in the body of a function that returns a compile-time value is refused for its own hidden binding

**Severity:** S3 (a valid program is refused with a message about code nobody wrote)

**Status: FIXED 2026-12-24** (v0.2.94, with the `??` operator, whose expansion had the same binding).

## Reproducer

```yo
next_of :: (fn(comptime(o) : Option(i32)) -> comptime(Option(i32)))({
  v :: try(o);
  Option(i32).Some(v + i32(1))
});
```

```text
error[E1104]: `:=` declares a runtime variable, but this is the body of a function that returns a compile-time value; declare the local with `::` (it is still mutable).
```

## Cause

`try(e)` expands to `{ __yo_try_s_K := e; __yo_try_match(__yo_try_s_K) }` (`src/evaluator/builtins/try.yo`), and such a
body has no `:=`.

## Fix

In such a body (`in_compile_time_fn_body`) the expansion binds with `::`. Test: `tests/try.test.yo`, "try in the body of
a function that returns a compile-time value".

What stays: a compile-time call in which the `return` is taken is refused, for `try`, `??` and a written `match` alike
([issue](../2026-12-24-a-return-in-an-operand-is-refused-in-a-compile-time-call-that-takes-it.md)).
