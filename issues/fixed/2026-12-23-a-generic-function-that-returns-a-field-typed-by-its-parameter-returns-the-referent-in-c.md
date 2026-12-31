# A generic function that returns a field typed by its parameter returns the referent in C

**Severity:** S2. A valid program fails in the C compiler.

**Status:** FIXED in v0.2.99.

Found 2026-12-23 by the tables of `VERDICTS-127` rule R. v0.2.92 and develop `8d0c1cf222` do the same.

## Reproducer

`issues/repros/2026-12-23-a-generic-function-that-returns-a-field-typed-by-its-parameter-returns-the-referent-in-c.yo`:

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
g :: (fn(generic(E : Type), x : H(E)) -> E)(x.v);
main :: (fn() -> unit)({
  a := i32(41);
  h := H(&i32)(v : &a);
  println(g(h).*);
});
export(main);
```

```text
error: incompatible integer to pointer conversion initializing 'const int32_t *' with an expression of type 'int32_t'; take the address with &
```

`x.v` is an `E`; at `E = &i32` the result is the reference that the field holds, and the C returns `*x.v`. Bound first (`y := x.v; y`) it is right, and since `VERDICTS-127` rule R `x.v.clone()` is too. A reference field reads as the place it refers to, and the return does not fold that place back to the pointer, as `_lowers_to_held_reference` does for a lowered call.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a result that is a field typed by the type parameter".
