# `ArrayList(&String)` is emitted before the `String` typedef (invalid C)

**Severity:** S2 — `yo check` accepts the program and the C compiler refuses it.

**Found:** 2026-12-23, by lane `v0293/ref-value-move`. In v0.2.92 and on develop.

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

Not traced past the output. The list's struct holds `*(&String)`, a pointer to a pointer to a newtype, and a newtype has no struct tag to declare ahead, so its `typedef` has to come first. #2667 ordered the array wrappers after such a typedef (`issues/fixed/2026-12-23-an-array-of-references-to-a-newtype-is-emitted-before-the-newtype.md`); the struct pass appears not to look through a raw pointer to a reference. `issues/fixed/2026-12-18-an-array-of-pointers-to-a-newtype-is-emitted-before-the-newtype.md` is the array form with a raw pointer.
