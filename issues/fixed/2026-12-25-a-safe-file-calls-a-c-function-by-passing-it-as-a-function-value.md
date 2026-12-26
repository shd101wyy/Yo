# A safe file calls a C function without `unsafe` by passing it as a function value

**Severity:** S1 — a file with no `unsafe` and no pragma reads any address: the program below ends with SIGSEGV

Found 2026-12-25 while testing the lowered IR's calls of C functions. Reproduced with the released v0.2.93.

```yo
extern("c", strlen : (fn(p : usize) -> usize));
call :: (fn(f : (fn(p : usize) -> usize), p : usize) -> usize)(f(p));
main :: (fn() -> unit)({
  _n := call(strlen, usize(1));
});
export(main);
```

It compiles without a message and the process ends with exit status 139. The same through a struct's field
(`Hook(run : strlen)`, then `(h.run)(usize(1))`) passes `yo check`.

A direct `strlen(usize(1))` is E1001 ("The call to extern "c" function 'strlen' is a raw operation: it must be written
inside `unsafe(...)`"), and so is a call through a variable, `f := strlen; f(usize(1))`, with or without a written type.

## Cause

The rule asks the callee's type whether it is an extern's (`meta.is_extern`). A parameter and a field have the type that
the program wrote, `fn(p : usize) -> usize`, which is no extern's, and an extern function is accepted there without a
word: the conversion loses the one mark the rule reads, and nothing asks for `unsafe` at the conversion.

The same loss made the mark depend on the order of the stores. A variable's type names the function the evaluator met
last, so after `(mut(f) : F) = C.toupper; if(!up, { f = yo_fn; });` the call `f(n)` needed no `unsafe` and `unsafe(f(n))`
was E1002, although `f` may hold `toupper`; with the stores the other way round `unsafe` was required.

Rule P covered a function value with a `*(T)` parameter, so `free` and its like were not reachable this way: what was
left is a C function whose contract is about plain numbers.

A runtime extern outside std (rule D6) had the same door: `run(X.__yo_async_blocking_begin)` with
`X :: import("std/sys/externs.yo")` passed `yo check`.

## Ruling

2026-12-26, on the question "should a C function need `unsafe` to become a function value?" (filed beside
`2026-12-25-a-call-through-a-variable-that-holds-a-c-function-calls-the-function-by-name.md`): yes. Making the value is
the raw operation, written `unsafe(C.toupper)`, and a call through a function value then needs `unsafe` only by rule P,
never by which function the evaluator met last. A `::` alias called by name is no value. Registry:
`MEMORY_SAFETY.extern-function-value`.

## Fix

`judge_extern_function_value` (`src/evaluator/calls/function.yo`) judges every evaluated name and `.` access whose type is
an extern function's: E1001 with its own text outside `unsafe(...)`. A call's callee, the right-hand side of a `::` alias
and `type_of`'s operand only name the function (`mark_function_name`). The value's type is marked
`FuncMeta.extern_is_held`, so a compile-time constant or field that holds one is called like any value. The gate of a call
asks whether the callee names an extern function, not whether its type came from one. `yo fix --unsafe-wraps` wraps the
name and removes the wraps of the calls.

Tests: `tests/c-function-value.test.yo` (a rejected twin for every place a value is made: argument, result, branch, field,
element, payload, binding, store, constant), `tests/cli-cases/a-c-function-value-outside-unsafe-is-rejected` (the text)
and `tests/cli-cases/fix-unsafe-wraps`.
