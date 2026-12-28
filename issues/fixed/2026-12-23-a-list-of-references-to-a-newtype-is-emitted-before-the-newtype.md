# `ArrayList(&String)` is emitted before the `String` typedef (invalid C)

**Severity:** S2 — `yo check` accepts the program and the C compiler refuses it.

**Found:** 2026-12-23, by lane `v0293/ref-value-move`. In v0.2.92 and on develop.

**Fixed:** 2026-12-28, v0.2.96.

## Reproducer

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  y := String.from("en");
  mut(rs) := ArrayList(&String).new();
  rs.push(&y);
});
export(main);
```

```text
error: unknown type name '__yo_t_10722670473874782983'
  925 |   __yo_t_10722670473874782983 const ** _ptr;
```

## Root cause

The list's struct holds `*(&String)`, a pointer to a pointer to a newtype. A newtype has no struct tag to declare ahead, so its `typedef` has to come first. `_pointee_spelling_newtype` (`src/codegen/types/generation.yo`) answers which newtype a pointer field waits for, and it looked at the pointee only: a newtype, or a nullable enum over one. A pointee that is itself a pointer or a reference answered none.

## Fix

`_pointee_spelling_newtype` follows a pointer or a reference to what it leads to, at any depth, and through the payload of a nullable enum.

## Tests

`tests/origins/unsound/list-of-references-to-a-newtype-pos.yo`: compiled and run under ASan.
