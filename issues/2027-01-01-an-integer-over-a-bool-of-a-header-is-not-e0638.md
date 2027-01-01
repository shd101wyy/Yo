# An integer declared for a `_Bool` of a header is not E0638

**Severity:** S2: a value changes without a message on its way into C.

- Filed: 2027-01-01, found while the values of a header's objects were repaired.
- Status: open. v0.2.99 and before.

`g.h` is `typedef struct { _Bool b; int n; } G; static G g = {1, 2};`.

```yo
{ println } :: import("std/fmt");
G :: struct(b : i32, n : i32);
derive(G, Copy, Clone);
c_include("\"g.h\"", G : Type, g : G);
main :: (fn() -> unit)({
  mut(x) := g;
  x.b = i32(2);
  y := x.b;
  println(&y);
});
export(main);
```

It prints 1. The manual says of a field that "a value keeps its value", both ways (docs/en-US/FFI.md, "The header checks the declaration"). `--backend llvm` refuses the program with E1510, since the two sizes differ.

## Workaround

Declare the field `bool`.

## Root cause

The header checker writes `p->b = a;` with `-Wconversion` as an error, and no C compiler warns of an integer that becomes a `_Bool`. An argument of a header's function whose parameter is a `_Bool` passes in the same way.

## Fix direction

For a field, the checker can ask `_Generic(p->b, _Bool: 1, default: 0)`, as the one of E0968 does. C has no such question for a function's parameter.
