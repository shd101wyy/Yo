# A list of references to `String` names a C type that is never declared

**Severity:** S2. A valid program fails in the C compiler.

**Fixed:** 2026-12-28, v0.2.96, with `issues/fixed/2026-12-23-a-list-of-references-to-a-newtype-is-emitted-before-the-newtype.md`, which is the same defect.

Found 2026-12-23 by the tables of `VERDICTS-127` rule R. v0.2.92 and develop `8d0c1cf222` do the same.

## Reproducer

`issues/repros/2026-12-23-a-list-of-references-to-string-names-a-c-type-that-is-never-declared.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");

main :: (fn() -> unit)({
  a := i32(41);
  s := String.from("hi");
  mut(l) := ArrayList(&String).new();
  l.push(&s);
  println(l(usize(0)));
});
export(main);
```

```text
error: unknown type name '__yo_t_5447517377822388415'
```

The C struct of `ArrayList(&String)` holds `T const ** _ptr` with `T` the C name of `String`, and is emitted before that name is declared. A pointer to a struct needs the forward `typedef` only. A program that uses `String` in an earlier type compiles, which is why the tests with lists of `&String` pass.
