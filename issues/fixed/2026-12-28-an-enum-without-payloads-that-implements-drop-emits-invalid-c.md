# An enum without payloads that implements `Drop` emits invalid C

**Severity:** S2: a valid program that `yo check` accepts does not compile.
**Status:** FIXED 2026-12-28 on `v0296/drop-and-names`
**Found:** 2026-12-28, writing the test of
`issues/fixed/2026-11-26-a-consuming-match-of-a-type-with-a-user-drop-never-runs-its-destructor.md`

```yo
{ println } :: import("std/fmt");
Q :: enum(X, Y);
impl(Q, Drop(drop : (fn(self : &mut Self) -> unit)(println("drop Q"))));
main :: (fn() -> unit)({
  q := Q.Y;
  println("end");
});
export(main);
```

```text
error: member reference base type '__yo_t_14955996187942527866' is not a structure or union
 1125 |   switch ((*__yo_v).tag) {
```

## Cause

The emitter writes a function per enum type that drops the active variant's fields (`_value_enum_rc_fn`,
`src/codegen/exprs/drop-dup.yo`), a `switch` on the value's `.tag`. An enum without payloads is a C `enum` and has no
`tag`.

## Fix

`generate_drop_code_for_value` runs the type's `Drop` and stops there: such a value holds nothing else.

Regression test: "an enum with no payload, one known at compile time, and an or-pattern" in
`tests/match-consumes-drop.test.yo`, and "an enum without payloads is dropped at its scope's end" there.
