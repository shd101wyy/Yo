# `addr_of` of a field of a `::` constant is no compile-time value, and `&` of it is one

**Severity:** S3 — a right program is refused; a constant of its own for the field's value is a way round

**Fixed (2026-12-31):** the reproducer compiles; the repairing commit was not identified. Pinned in `tests/ptr-constant-address.test.yo`.

**Found**: 2026-12-26, x86_64 Linux, a compiler of develop `ca5ff5db39`, while writing `tests/llvm/values.yo`.

```yo
Outer :: struct(n : i32, last : i64);
_NEST :: Outer(n : i32(-20), last : i64(600));
Held :: struct(p : *i64);
_HELD :: Held(p : unsafe(addr_of(_NEST.last)));
main :: (fn() -> unit)({});
export(main);
```

```
error: Expected compile-time value for "_HELD".
Got runtime value. Please consider using ":=" instead of "::":
Held(p : unsafe(addr_of((_NEST.last))))
```

Accepted in the same place: `addr_of(_WHOLE)` of a whole `::` constant, and `&_NEST.last`, `&_NUMS(usize(1))`
in a field of type `&(T, static)`. The object and its address are as fixed for the one spelling as for the other.

**Cause**: not looked into.
