# `unsafe` by another name is an internal compiler error

**Severity:** S3 (a loud failure, but `yo check` accepts the program)
**Found:** 2026-12-31 in v0.2.97, while the constructors by another name were
repaired (`issues/fixed/2026-12-31-a-result-by-another-name-is-dropped-without-a-word.md`).

```yo ignore
{ println } :: import("std/fmt");
U :: unsafe;
main :: (fn() -> unit)({
  x := i32(5);
  p := U(addr_of(x));
  println(U(p.*));
});
export(main);
```

`yo check` says "evaluator OK" and warns that `x` and `p` are unused.
`yo compile`:

```text
error[E1301]: internal compiler error: Failed to transpile part of main's body — the emitted C for "__yo_user_main" contains an untranspiled expression, so the program would run without it
```

`M :: match;`, `return`, `try` and `while` are each E0401 (`Variable "match" not
found.`), as a form is no value. `unsafe` alone is accepted there, and the call
of the new name evaluates nothing. It should be E0401 too.
