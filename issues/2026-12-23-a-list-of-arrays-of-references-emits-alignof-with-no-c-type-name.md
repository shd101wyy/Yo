# A list of arrays of references emits `_Alignof` with no C type name

**Severity:** S2 — a valid program passes `yo check` and does not compile.

**Status:** OPEN, seen on develop 7c281c71f9.

**Found:** 2026-12-23, by lane `array-origins`, compiling the accepted control of a list-element store.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
_mk :: (fn(generic(E : Type), e : E) -> Array(E, usize(1)))(Array(E, usize(1))(e));
main :: (fn() -> unit)({
  x := i32(1);
  r := &x;
  mut(h) := ArrayList(Array(&i32, usize(1))).new();
  h.push(_mk(r));
});
export(main);
```

`yo check` exits 0. `yo compile --cc clang` fails:

```text
error: expected expression
_Alignof(/* Error: no C type name for Array(&i32, 1) */)
yo: error: compile: C compiler failed (exit 1)
```

With `i32` in place of `&i32` the program compiled when the report was filed (not re-run).

## Root cause

Read, not traced. `issues/fixed/2026-11-24-an-arraylist-of-a-static-reference-emits-alignof-with-no-c-type-name.md` is the same error for an element that is itself a reference: `align_of` of a reference was not folded, and a reference type is not in the registry of collected C types. An array of references is a level further out and still takes that path.

## Workaround

Put the array in a struct field, or use a list of lists.
