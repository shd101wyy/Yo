# A store written `addr_of(C).* = v` in a function body runs at compile time

**Severity:** S1 — silently wrong results: the store happens although the code that holds it never runs.

**Status:** open. Confirmed on the released v0.2.93 (x86_64 Linux).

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

## Direction

In the body of a function that runs, a `.*` of the address of a `::` constant is a run-time place: no folded read, no compile-time store. The address itself can stay known. `addr_of(C.f)` already behaves so in a function body.
