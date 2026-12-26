# Two `::` constants with equal initializers are one object in the emitted C

**Severity:** S1 — silently wrong results: a write through `addr_of` of one constant changes another constant.

**Status:** fixed on `v0295/constant-object-identity`. Confirmed on the released v0.2.93 (x86_64 Linux).

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
{ atomic_size_t, atomic_store_size_t, atomic_load_size_t, memory_order_seq_cst } :: import("std/libc/stdatomic");
_HITS :: atomic_size_t(usize(0));
_MISSES :: atomic_size_t(usize(0));
hit :: (fn() -> unit)(unsafe(atomic_store_size_t(addr_of(_HITS), usize(5), memory_order_seq_cst)));
misses :: (fn() -> usize)(unsafe(atomic_load_size_t(addr_of(_MISSES), memory_order_seq_cst)));
main :: (fn() -> unit)({
  hit();
  println(`misses ${misses()}`);
});
export(main);
```

It prints `misses 5`. Nothing wrote `_MISSES`, so it should print `misses 0`.

The same holds without a write: `addr_of(A) == addr_of(B)` is true for `A :: i32(9)` and `B :: i32(9)`, and for a `::` inside a generic function whose value is the same in two instances.

## Cause

`CodeGenContext.comptime_pointer_static` (`src/codegen/utils/index.yo`) names the static object of an addressed constant by its content: the key is `<C type>=<initializer>`. Two constants with the same type and initializer get one `__yo_cptr_<n>`. The object is not `const`, and std writes to such objects.

In std, `_REPORT_SLOT` of `std/heap/tlsf.yo` and `_REPORT_SLOT` of `std/heap/debug.yo` are both `atomic_size_t(usize(0))`. A program with `global_allocator :: Debug(unsafe(Tlsf(addr_of(_REGION), report_at_exit : true)), report_at_exit : true);` stored both heaps' addresses in one slot. On v0.2.93 it prints the report of `Debug`, whose address was stored last, and never exits: the report of `Tlsf` reads its lock out of `Debug`'s counts and waits for it.

Three more faults of the same address came out of the tests:

- `addr_of(C.f)` of a constant struct's field, and `addr_of(C(i))` at a run-time index, pointed at a compound literal on the stack, not into the constant. The pointer dangled once the block ended.
- `addr_of(m.C)` through a module's name was the address of a stack temporary too.
- `addr_of(T.C)` of an associated constant was the same.

## Fix

`src/constant-object.yo` names the object of a constant and the place an expression names in it. The key is the constant's declaration (its name, canonical module path and position), with the instances of the generic functions it is written in and the copy of a loop unrolled at compile time. An import, a rename and a re-export carry the exporter's key.

The key travels with the values that hold an address: `PtrVal.place` for `addr_of(C)`, and `LentVal` for `&C` in a reference slot of a constant. `CodeGenContext.comptime_pointer_static` keys the static by it, and the specialization cache tells two arguments apart that differ in it alone.

Tests: `tests/constant-object-identity.test.yo`, `tests/cli-cases/heap-debug-over-tlsf-reports-both`.
