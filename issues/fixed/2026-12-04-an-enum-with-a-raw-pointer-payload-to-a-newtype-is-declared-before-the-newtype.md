# An enum with a raw-pointer payload to a newtype is declared before the newtype, so the C does not compile

**Severity:** S2 — a valid program fails the C build: an enum (a `Result`, an `Option` that is not a nullable pointer, a user enum) or a tuple whose payload is a raw pointer to a newtype (`*String`, `*Box(T)`, `*Rc(T)`) can name the newtype's typedef before it is declared.

Found 2026-12-04 while writing `std/heap/pool.yo` (ZIG_STYLE_ALLOCATORS A6): `MemoryPool(String).create` returns `Result(*String, AllocError)`. Reproduced on develop `755cc0f26` with the v0.2.83 seed against the tree's `std/`.

## Reproducer

```yo
pragma(Pragma.AllowUnsafe);
{ String } :: import("std/string");
{ AllocError } :: import("std/allocator");
{ println } :: import("std/fmt");
Holder :: (fn(comptime(T) : Type) -> comptime(Type))(struct(slot : ?*void));
impl(
  generic(T : Type),
  Holder(T),
  put : (fn(self : &mut Self, value : T) -> Result(*T, AllocError))({
    p := (*T)(self.slot.unwrap());
    unsafe(consume(p.* = value));
    .Ok(p)
  })
);
main :: (fn() -> unit)({
  mut(storage) := String.from("");
  mut(h) := Holder(String)(slot : .Some((*void)(addr_of(storage))));
  _old := h.put(String.from("hello"));
  println(`${storage.len()}`);
});
export(main);
```

```
tmp/nt/g.c:1036:5: error: unknown type name '__yo_t_17744305763955345938'
    __yo_t_17744305763955345938* __yo_v_value;
yo: error: compile: C compiler failed (exit 1) on tmp/nt/g.c
```

The `Result(*(T), AllocError)` union names `String`'s typedef (`typedef … __yo_t_17744305763955345938; // String : String (newtype - zero-cost abstraction)`), which is emitted about a hundred lines later. Whether it shows depends on the order the type registry happens to hold the two types in: the same `Result(*String, AllocError)` written in a non-generic function compiled.

## Root cause

`generate_type_declarations` (`src/codegen/types/generation.yo`) orders the type declarations topologically. A struct's pointer field gets an edge to a newtype pointee (`_walk_pointee_newtype`): a struct pointee needs only its forward declaration, but a newtype is spelled by its typedef, which cannot be forward-declared. The enum and tuple branches of the same walk called only `_walk_by_value_dep`, which follows references (`issues/fixed/2026-11-05-an-option-of-a-reference-to-a-newtype-is-declared-before-the-newtype.md`) but not raw pointers, so an enum payload or a tuple element `*NT` / `?*NT` added no edge.

## Fix

The enum-payload and tuple-element branches add the same `_walk_pointee_newtype` edge as the struct-field branch.

## Test

`tests/ptr.test.yo`, "a raw pointer to a newtype is a valid enum payload": an enum whose payloads are `*String`, `*Box(_PtrLater)` and `*Rc(_PtrLater)` with `_PtrLater` declared after it, and a `Result(*T, i32)` returned from a generic body at `T = String`. The batch fails the C build on develop (`unknown type name`).
