# `addr_of(unsafe(p.*.field))` takes the address of a silent copy

**Severity:** S2. A program that checks and runs writes through the pointer into a temporary, so the write is lost
with no diagnostic.

Found 2026-12-12 while building `heap.Tlsf`'s global face (VERDICTS-115), on seed `yo 0.2.87` and a tree build of
branch `v0289/c0end`: `TlsfAlloc`'s methods passed `addr_of(unsafe(state.*.global))` to the heap code, which set up
the heap in a copy on every call, so the first `free` found no heap (`Called unwrap on a None value`). Not fixed:
`std/heap/tlsf.yo` and `std/heap/debug.yo` write `unsafe(addr_of(state.*.global))`, as `std/heap/registry.yo` does.

Fixed 2026-12-15 by lane v90-cgen-s2 (branch `v0290/cgen-s2`); see "Fix".

## Reproducer

`issues/repros/2026-12-12-addr-of-an-unsafe-block-takes-the-address-of-a-silent-copy/main.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ printf } :: import("std/libc/stdio");
Inner :: struct(n : i32);
Outer :: struct(inner : Inner);
bump :: (fn(p : *Inner) -> unit)({
  unsafe(p.*.n = (p.*.n + i32(1)));
});
main :: (fn() -> unit)({
  mut(o) := Outer(inner : Inner(n : i32(0)));
  q := addr_of(o);
  bump(addr_of(unsafe(q.*.inner)));
  _ := unsafe(printf("through addr_of(unsafe(..)): %d\n", o.inner.n));
  bump(unsafe(addr_of(q.*.inner)));
  _ := unsafe(printf("through unsafe(addr_of(..)): %d\n", o.inner.n));
});
export(main);
```

```text
$ yo compile main.yo -o main && ./main
through addr_of(unsafe(..)): 0
through unsafe(addr_of(..)): 1
```

The emitted C for the first form copies the field into a local and passes the local's address:

```c
__yo_t_... tmp = (*__yo_v_state).__yo_v_global;
__yo_t_...* p = (&tmp);
```

## Root cause

`unsafe(e)` is a block whose result is a value, so `addr_of` sees an rvalue and materializes it in a temporary.
`addr_of` of a non-place should be rejected (or `unsafe(place)` should stay a place, as a parenthesized place does).

## Fix

`unsafe(place)` stays the place, the first of the two choices above. `unsafe(e)` only lifts the gates while `e` is
evaluated, and its node already shares `e`'s `ExprInfo` (`evaluate_unsafe`) and emits `e` as it is, so the only
code that saw a value there was the place test of the address-of: `generate_address_of` (`src/codegen/exprs/ptr-fns.yo`)
spills any call-shaped operand that is not a `.` chain into a temp, and `unsafe(...)` is call-shaped. A new
`ast_expr_strip_unsafe` (`src/expr.yo`) reads through any nesting of `unsafe(...)`; the address-of's emitter and its
evaluator (`evaluate_address_call`, `src/evaluator/builtins/ptr-fns.yo`) ask their place questions of what it
returns: the spill test, the fixed-array element's address and the index-trait address in codegen; the `IndexMut`
promotion, E0921 (`addr_of` of a `&T` parameter's place) and the aggregate type in the evaluator. Before the fix
`addr_of(unsafe(x.*))` on a by-value `&T` parameter also escaped E0921 and addressed the callee's copy.

Rejecting `addr_of` of every non-place is not part of this fix: `addr_of(f())` spilling a call's result is used
(`generate_address_of`'s rvalue arm) and is a separate question.

## Test

`tests/addr-of.test.yo`, "addr_of(unsafe(place)) is the place's address, not a copy's": a field through a raw
pointer (the reproducer), nested `unsafe`, the `unsafe(addr_of(..))` spelling, a fixed-array element, the address
compared with the bare place's, and E0921 through `unsafe(...)`. It failed before the fix (the count read 0) and
passes after.
