# The value behind an element that is a reference cannot be read as `xs(i).*`

**Status:** fixed (v0.2.93). Test: `tests/ref-of-ref.test.yo`, "xs(i).* and xs(i).*.n".

**Severity:** S2. A correct program is rejected, with a message that does not say why. The workaround is to bind the element first: `q := xs(usize(0)); q.*`.

Found 2026-12-23. v0.2.92 rejects it too; v0.2.91 did with `.to_string()` behind it, as E0610.

## Reproducer

`issues/repros/2026-12-23-an-element-that-is-a-reference-is-not-dereferenced-in-place.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  a := i32(41);
  mut(xs) := ArrayList(&i32).new();
  xs.push(&a);
  (v : i32) = xs(usize(0)).*;
  println(v.to_string());
});
export(main);
```

```text
error: Failed to evaluate right-hand side of assignment: (xs(usize(0)).(*))
```

## Root cause (not located)

`.*` on a call that is a subscript over an `ArrayList(&T)` leaves the node without a type, and the binding reports only that. The error has no code.

## Test

The reproducer in `tests/ref-of-ref.test.yo`, with a struct element (`xs(usize(0)).*.n`) beside it.
