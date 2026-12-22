# A list of arrays of references emits `_Alignof` with no C type name

**Severity:** S2: a valid program passes `yo check` and does not compile. The emitted C is refused by the C compiler.

**Found:** 2026-12-23, by lane `array-origins`, compiling the control `tests/origins/unsound/list-element-element-store-pos.yo`. v0.2.91 has it.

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

`yo check` exits 0. `yo compile` fails:

```text
error: expected expression
_Alignof(/* Error: no C type name for Array(&T, 1) */)
```

With `i32` in place of `&i32` the program compiles.

## Cause (read, not traced)

`issues/fixed/2026-11-24-an-arraylist-of-a-static-reference-emits-alignof-with-no-c-type-name.md` is the same error for an element that is itself a reference: `align_of` of a reference was not folded, and a reference type is not in the registry of collected C types. An array of references is a level further out and still takes that path.

## Workaround

Put the array in a struct field, or use a list of lists.
