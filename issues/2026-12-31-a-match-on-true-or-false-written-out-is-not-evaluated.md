# A `match` on the literal `true` or `false` fails to evaluate its subject

**Severity:** S3 (a valid program is refused; the message names the subject and no reason)

**Found:** 2026-12-31. v0.2.97 has it too.

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := match(true, true => i32(1), false => i32(2));
  println(`${x}`);
});
export(main);
```

```text
error: Failed to evaluate the match scrutinee expression: true
```

`match(i32(3), i32(3) => …, _ => …)` works, and so does a `match` on a variable
or a constant that is `true`. The cause is not traced.

2027-01-01: the same for an untyped number and for a string written out, `match(1, 1 => …, _ => …)`
and `match("a", "a" => …, _ => …)`.
