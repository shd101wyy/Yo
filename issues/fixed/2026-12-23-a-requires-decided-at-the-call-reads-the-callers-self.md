# A `requires` over compile-time values, decided at the call, reads the caller's `Self`

**Status:** fixed (v0.2.93).
**Severity:** S2: a correct call is refused with E1109. A wrong one is not refused when it is compiled; the check at run time still stops it.

Found 2026-12-23 by lane v93-self-in-default. New in v0.2.92, with the clauses decided at the call (#2631).

## Reproducer

```yo
{ println } :: import("std/fmt");
B :: struct(b : u64);
impl(
  B,
  d : (fn(self : &Self, comptime(n) : usize, requires(n == size_of(Self))) -> usize)({
    self;
    n
  })
);
A :: struct(a : u8);
impl(
  A,
  m : (fn(self : &Self) -> usize)({
    self;
    b := B(b : u64(1));
    b.d(usize(8))
  })
);
main :: (fn() -> unit)({
  a := A(a : u8(1));
  println(`${a.m()}`);
});
export(main);
```

```
error[E1109]: The `requires` clause `n == size_of(Self)` of `(b.d)` is false at this call with n = 8.
```

`b.d(usize(1))` compiled and failed at run time. A static call (`B.d(usize(8))`) and a generic `impl`'s members did the
same.

## Root cause

`_requires_decided_false` (`src/evaluator/calls/helper.yo`) evaluates the clause in the callee's environment, but with
the caller's `ctx.self_type`, which `Self` reads first.

## Fix

Both call paths pass the callee's `Self` (`check_decided_requires_for_call`, `callee_self`): the receiver. When a call
does not tell it, the clause is left to the check at run time.

Test: `tests/decided-requires-self.test.yo`.
