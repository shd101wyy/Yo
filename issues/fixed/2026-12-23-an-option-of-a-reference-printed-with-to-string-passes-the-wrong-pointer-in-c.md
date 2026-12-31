# An `Option(&i32)` printed with `to_string()` passes the wrong pointer in C

**Severity:** S2. A valid program fails in the C compiler.

**Status:** FIXED in v0.2.99.

Found 2026-12-23 by the tables of `VERDICTS-127` rule R. v0.2.92 and develop `8d0c1cf222` do the same.

## Reproducer

`issues/repros/2026-12-23-an-option-of-a-reference-printed-with-to-string-passes-the-wrong-pointer-in-c.yo`:

```yo
{ println } :: import("std/fmt");

main :: (fn() -> unit)({
  a := i32(41);
  o := Option(&i32).Some(&a);
  println(o.to_string());
});
export(main);
```

```text
error: incompatible pointer types passing 'int32_t *' to parameter of type 'const int32_t **'
```

`Display` of `Option(T)` forwards its payload to `T`'s `fmt` at a slot `&T`. At `T = &i32` the slot is `&&i32` and the C passes the reference itself, one level short. `Option(i32)` prints. Not traced further.

## Fixed

The tree emitter lost the reference: it printed a field, an element or a parameter that holds a reference as the place it refers to, and each consumer had to take the address again. A body that is lowered to YIR states each read as the reference, a loan of its slot or its referent, and the printer writes that. With one compiler (e298e7ce56) the reproducer fails through the tree emitter (`YO_EMIT_VIA=tree`) and runs, with the right value, through the default printer and with `--backend llvm`.

Test: `tests/reference-type-arguments.test.yo`, "the text of a value that holds a reference, and of an Impl(Display) given one".
