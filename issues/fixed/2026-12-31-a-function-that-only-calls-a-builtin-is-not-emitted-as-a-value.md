# A function that only calls a builtin is not emitted when it is taken as a value

**Severity:** S2 — a program that passes `check` fails in the C compiler (`use of undeclared identifier`); calling the function directly works.

**Status:** fixed (v0.2.99). Test: `tests/builtin-call-function-value.test.yo`. **Found:** 2026-12-31, when a C compiler read the C of
every function of `std` that has a value of its own.
v0.2.96 has the fault, and so have both
printers of a compiler that still has two.

## Repro

```yo
{ last_errno } :: import("std/libc/errno");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  f := last_errno;
  println(f());
});
export(main);
```

`yo check` passes, and `yo compile` ends in

```text
error: use of undeclared identifier 'yo_id_10210230095746161577469001'
```

A direct call of `last_errno()` in the same program does not help.

## Root cause

`last_errno`'s body is one call of a builtin (`__yo_errno()`) with its own
parameters in order, so
`is_function_value_with_only_builtin_yo_inline_function_call`
(src/codegen/utils/index.yo) holds. Each call of such a function prints the
builtin in its place, and src/codegen/functions/declarations.yo writes neither a
declaration nor a definition of it. A function value names the function all the
same (`(void*)yo_id_…`).

`issues/fixed/a-generic-types-function-taken-as-a-value-is-not-emitted.md` ends in the
same words from the C compiler and has another cause: there the function is
never specialized.

## Fix

`declare_value_function` declares such a function when either printer first asks for its address, and `generate_value_functions` writes the
definitions after everything that can write a function value. Calls stay the builtin itself.
