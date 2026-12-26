# A store written `addr_of(C).* = v` in a function body runs at compile time

**Severity:** S1 — silently wrong results: the store happens although the code that holds it never runs.

**Status:** fixed on `v0295/constant-address-store`. Confirmed on the released v0.2.93 (x86_64 Linux).

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
_A :: i32(9);
rd :: (fn(p : *i32) -> i32)(unsafe(p.*));
sometimes :: (fn(yes : bool) -> unit)({
  if(yes, {
    unsafe(addr_of(_A).* = i32(8));
  });
});
main :: (fn() -> unit)({
  sometimes(false);
  println(`${unsafe(rd(addr_of(_A)))}`);
});
export(main);
```

It prints `8`. The store is under `if(yes, …)` and `yes` is `false`, so it should print `9`.

A read has the same fault from the other side: after `wr(addr_of(_A), i32(7))` through a function, `addr_of(_A).*` written in place still gives the value the compiler knows, not `7`.

## Cause

`evaluate_address_call` (`src/evaluator/builtins/ptr-fns.yo`) gives `addr_of(C)` a compile-time pointer (`PtrVal`) that shares the constant's value cell. An assignment through a compile-time pointer writes the cell while the function is evaluated, and emits no code. The constant's static then starts with the new value. A read through such a pointer is folded in the same way.

In a compile-time function that is what a pointer is for. In a function that runs, the store and the read are run-time operations on the constant's object.

Two neighbours came out of the tests:

- A store of a run-time value, `addr_of(C).* = v` with `v` a parameter, was invalid C: `cannot take the address of an rvalue of type 'int'`.
- `addr_of(LIST).*(i) = v` on a constant array was refused with "Function body is not evaluated correctly", a message about the prelude.

## Fix

In code that runs, the evaluator reads and writes nothing through the address of a constant: `.*` and a member access on it are run-time places (`is_run_time_constant_address`, `src/evaluator/utils.yo`), so the emitted C holds the store and the read. The address itself stays a compile-time value, and the constant's name still reads the compile-time value.

A module-level initializer, a compile-time function and a compile-time call store and read as before.

Test: `tests/constant-address-store.test.yo`.
