# An `Option(&i32)` printed with `to_string()` passes the wrong pointer in C

**Severity:** S2. A valid program fails in the C compiler.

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
