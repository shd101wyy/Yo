# A binding of a `never` value is E0901 at its use, or invalid C when it is not used

**Severity:** S2 — `(x : i32) = panic("todo")` is a valid declaration, and `x` cannot be read afterwards: the
diagnostic says that `never` is move-only and suggests `derive(never, Copy, Clone)`. If nothing reads `x`, `yo check`
passes and the emitted C does not compile.

Found 2026-12-22 while fixing
`issues/fixed/2026-12-22-a-runtime-ensures-rejects-a-body-that-only-panics.md`, with v0.2.91.

## Reproducer

```yo
{ panic } :: import("std/assert");
f :: (fn(n : i32) -> i32)({
  (x : i32) = panic("todo");
  x
});
main :: (fn() -> unit)({
  _ := f(i32(2));
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `x`, whose type `never` is move-only (it is neither `Copy` nor `Clone`), and it cannot be moved either: it is borrowed (a `&T` parameter or a `match`/`for` binding), and a borrow cannot give the value away. Take the parameter by value (`x : T`, without `&`) to own it.
  --> p7.yo:4:3
```

With `n` as the tail instead of `x`, `yo check` passes and `yo compile` writes

```c
  void __yo_v_x = ;
```

`x := panic("todo");` does the same in both cases.

## Root cause

- `src/evaluator/exprs/assignment.yo` gives a typed declaration the type of its value (`nv_value_ty`; only a tuple
  keeps the declared type), so `x : i32` becomes `x : never`.
- `src/codegen/exprs/assignment.yo` and `src/codegen/exprs/init-assignment.yo` render `<type> <name> = <value>;`
  without asking whether the value has type `never`, whose rendering is empty and whose C type is `void`.

## Fix direction

Keep the declared type of a typed declaration when the value is `never` (the arm join does this already: a `never`
arm does not constrain the result). In codegen, emit a `never` right side as a statement; a typed declaration then
declares its name without a value, and an untyped one declares nothing. An untyped `x := panic("todo")` has no type
to give `x`; a read of `x` after it can never run, and needs a message that says so in place of E0901's.

## Test

To land with the fix: the reproducer, its unread form and the `:=` form as `tests/` rows that compile.
