# A typed `::` is accepted in a struct and refused as a statement, and the statement's help changes the meaning

**Severity:** S3 — An inconsistency and a misleading help; nothing wrong is compiled.

**Status:** FIXED in v0.2.99. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ println } :: import("std/fmt");
S :: struct(x : i32, (tag : i64) :: 7);
(N : i64) :: 7;
main :: (fn() -> unit)({
  println(`${S.tag}`);
});
export(main);
```

**Output:**

```text
error: Unexpected use of ":" in type declaration with "::". Please consider using "=":
(N : i64) = 7
  --> typed-constant.yo:3:4
```

Line 2 is accepted, and the type is used: `(small : u8) :: 300` in a struct is E1102. The help for line 3 gives
`(N : i64) = 7`, which is a run-time global; the constant that was written is `(comptime(N) : i64) = 7` or
`N :: i64(7)`.

**Expected:** both refused with one coded message that gives `(comptime(name) : T) = v`.

**Cause:** the statement is refused at `src/evaluator/exprs/initialization-assignment.yo:3108` with one text for
`:=` and `::`; the struct field (`src/evaluator/types/field.yo:354`) takes the left of `::` as the label and still
reads its `name : T`.

**Planned repair (v0.2.99):** one coded error for the typed forms with `:=` and `::`, as a statement and as a struct field.

## Repair

E0647 for `(x : T) := v` and `(x : T) :: v`, as a statement and as a field of a struct, and for a field `tag := v`. The
repair writes `(x : T) = v` or `(comptime(x) : T) = v`.

Test: `tests/typed-binding-forms.test.yo`.
