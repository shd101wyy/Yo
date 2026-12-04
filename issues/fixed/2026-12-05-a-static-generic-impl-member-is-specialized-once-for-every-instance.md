# A static generic-impl member is specialized once for every instance

**Severity:** S1 — silent wrong code. A member of a generic impl with no `self` parameter, whose parameter and result types do not mention the impl's binder, runs the FIRST instance's specialization for every later instance. `std/heap/pool.yo`'s `MemoryPool(T)._slot_size()` returned `size_of(Triple)` (24) for a `MemoryPool(u8)`; in the other order a 24-byte item gets an 8-byte slot, a heap overflow from code that type-checks.

Found 2026-12-05 by `std/heap/pool.test.yo` (ZIG_STYLE_ALLOCATORS A6): its tests pass one by one and fail in one batch. Reproduced on develop `755cc0f26` (stage 1 built from the tree) and with the v0.2.83 seed.

## Reproducer

```yo
{ println } :: import("std/fmt");
Sz :: (fn(comptime(T) : Type) -> comptime(Type))(struct(x : u8));
impl(
  generic(T : Type),
  Sz(T),
  size : (fn() -> usize)(size_of(T)),
  size_of_self : (fn(self : &Self) -> usize)(size_of(T))
);
main :: (fn() -> unit)({
  a := Sz(u64)(x : u8(0));
  b := Sz(u8)(x : u8(0));
  println(`${Sz(u64).size()} ${Sz(u8).size()} ${a.size_of_self()} ${b.size_of_self()}`);
});
export(main);
```

Prints `8 8 8 1`; the second number must be `1`. `yo check` is silent. Both calls name one C function:

```
size_t _file____home_temp_75995069411051954310 = yo_id_17039734126663464819000000__ret_usize();
size_t _file____home_temp_69475658149787629990 = yo_id_17039734126663464819000000__ret_usize();
```

## Root cause

An impl member carries no `generic` of its own: `_inject_forall_captures` (`src/evaluator/values/impl.yo`) appends the impl's bindings (`T`) and the matched receiver (`Self`) to the member's captures and keeps its `func_id`. `create_specialized_function_inline` (`src/evaluator/calls/helper.yo`) keys a specialization on the function's own generic arguments, its comptime parameters, its runtime parameter types and, when the declared result mentions a `SomeT`, the resolved result (the fix for `HashMap(K, V).with_capacity`). None of those differs between `Sz(u64).size` and `Sz(u8).size`, so the cache returned the first specialization and the signature gave both the same C name. A member with `self` is told apart by its `self` parameter's type.

## Fix

A member with a `Self` capture and no `self` parameter adds the captured receiver to its specialization's cache key and a `_self_<type key>` segment to its specialized `func_id`, gated like the result probe beside it.

## Test

`tests/impl.test.yo`, "a static generic-impl member is specialized per instance": `size()` and a `twice(n : usize)` whose parameter does not mention `T`, at `u64`, `u8` and `u16`. It fails on develop (`u8 after u64`).
