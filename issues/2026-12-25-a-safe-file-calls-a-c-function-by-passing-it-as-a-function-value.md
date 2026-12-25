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

## Fix

Giving an extern function where the slot's type is a plain function type is the raw operation (E1001 at the argument, the
field, the element, the result), so `call(unsafe(strlen), usize(1))` says who answers for it. Rejecting tests: the
program above and the field form.
