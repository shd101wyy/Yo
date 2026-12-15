# `addr_of(unsafe(p.*.field))` takes the address of a silent copy

**Severity:** S2. A program that checks and runs writes through the pointer into a temporary, so the write is lost
with no diagnostic.

Found 2026-12-12 while building `heap.Tlsf`'s global face (VERDICTS-115), on seed `yo 0.2.87` and a tree build of
branch `v0289/c0end`: `TlsfAlloc`'s methods passed `addr_of(unsafe(state.*.global))` to the heap code, which set up
the heap in a copy on every call, so the first `free` found no heap (`Called unwrap on a None value`). Not fixed:
`std/heap/tlsf.yo` and `std/heap/debug.yo` write `unsafe(addr_of(state.*.global))`, as `std/heap/registry.yo` does.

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

## Test

When fixed: a `tests/` case with the reproducer's first form, expecting either the place's address (the count reads 1)
or the compile error the fix chooses.
