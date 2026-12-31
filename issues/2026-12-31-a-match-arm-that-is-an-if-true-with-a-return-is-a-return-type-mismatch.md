# A `match` arm `if(true, { return(…); })` in a function with a result is E0605

**Severity:** S3 (a valid program is refused)

**Found:** 2026-12-31. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
f :: (fn(v : i32) -> i32)({
  match(
    v,
    i32(1) => (),
    i32(3) => if(true, {
      return(i32(5));
    }),
    _ => ()
  );
  v
});
main :: (fn() -> unit)({
  println(`${f(i32(3))}`);
});
export(main);
```

```text
error[E0605]: Return type mismatch. Expected type "i32", but got "unit".
```

With a condition that is not known at compile time, `if(v == i32(3), { return(i32(5)); })`,
the program compiles and prints 5. The cause is not traced.
