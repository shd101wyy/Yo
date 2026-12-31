# `the(T, v)` over a run-time value and `va_start` pass `yo check` and have no code generation

**Severity:** S2 — a valid program that annotates a run-time value with `the(T, v)` passes `yo check` and does
not compile; the message is the C compiler's and names neither `the` nor the line.

**2026-12-31:** the `the(T, v)` half is repaired: the reproducer compiles and passes with yo-b1b (e298e7ce56), and
`tests/the-builtin.test.yo` pins it (the repairing commit was not identified). What stays open is `va_start`
(the second program under Symptom and the second point of Fix).

**Status:** OPEN. Found 2026-12-23 by the `lir-kinds` lane, which reads where each builtin call head gets its C.

## Reproducer

`issues/repros/2026-12-23-the-and-va-start-have-no-code-generation.yo`:

```yo
{ assert } :: import("std/assert");
f :: (fn(x : i32) -> i32)(the(i32, x));
main :: (fn() -> unit)({
  assert(f(runtime(i32(3))) == i32(3));
});
export(main);
```

`yo check` ends with `evaluator OK`, rc 0. `yo compile`, rc 1:

```text
error: call to 'yo_id_3463962483942935779000000' declared with 'error' attribute: yo: the body of yo_id_3463962483942935779000000 failed to transpile — its definition-time evaluation failed and was swallowed (run yo check with YO_DEBUG_SWALLOW=1); this call would abort at runtime
```

The message is also wrong: no evaluation failed.

`va_start(args, n)` with `(args : va_list)` (`std/libc/stdio`) in an unsafe-capable file gives the same error.

## Root cause

- `evaluate_the` (`src/evaluator/builtins/the.yo`) returns the call node with `T` as its type and records no
  lowering. `generate_func_call` (`src/codegen/exprs/generation.yo`) has no arm for `BF_THE`: with no known value
  the node falls through to `generate_other_function_call`, which finds no callee and answers `.None`. A
  `the` whose value is known at compile time emits that value. No file of `tests/`, `std/` or `src/` calls `the`.
- `evaluate_va_start` (`src/evaluator/builtins/va-start.yo`) returns its node with a run-time `unit`, and no
  file of `src/codegen/` names `BF_VA_START`.

## Fix

- `the(T, v)` is `v`: read the node as its operand, as `unsafe(e)` is (`ast_transparent_node`), so that its
  moves, drops and borrows are the operand's too.
- `va_start` needs a rule first. The one test of a C-variadic function written in Yo is commented out
  (`tests/fn.test.yo`, "Test variadic function"). Removing the builtin is the smaller change.

The lowering's table (`src/evaluator/yir-build/kinds.yo`) has `the` as a transparent wrapper.
