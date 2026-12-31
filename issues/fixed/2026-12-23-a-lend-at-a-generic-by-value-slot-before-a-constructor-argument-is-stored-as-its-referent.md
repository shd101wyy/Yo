# A lend at a generic by-value parameter, followed by a constructor argument, is stored as its referent

**Severity:** S2. A valid program fails in the C compiler.

**Status:** FIXED in v0.2.99.

Found 2026-12-23 by the tables of `VERDICTS-127` rule R. v0.2.92 and develop `8d0c1cf222` do the same.

## Reproducer

`issues/repros/2026-12-23-a-lend-at-a-generic-by-value-slot-before-a-constructor-argument-is-stored-as-its-referent.yo`:

```yo
{ println } :: import("std/fmt");
H :: (fn(comptime(T) : Type) -> comptime(Type))(struct(v : T));
g :: (fn(generic(E : Type), v : E, x : H(E)) -> i32)(i32(1));
main :: (fn() -> unit)({
  a := i32(41);
  println(g(&a, H(&i32)(v : &a)));
});
export(main);
```

```text
error: incompatible integer to pointer conversion initializing 'const int32_t *' with an expression of type 'int32_t'; take the address with &
```

`&a` at `v : E` with `E = &i32`. The next argument is a constructor whose code runs before the call, so `sequence_operand` first stores `&a` in `__yo_seq_0`, and writes `a` there. With the constructor bound to a local first, or with `v : &i32` in place of `v : E`, it compiles.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "a lend at a by-value parameter before an argument that is built".
