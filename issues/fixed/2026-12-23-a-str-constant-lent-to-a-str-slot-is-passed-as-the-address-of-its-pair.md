# A `&str` constant lent to a `&str` slot is passed as the address of its pair

**Severity:** S2. A valid program fails in the C compiler. On develop only, from ba9984c5e2 (#2662) on; no release has it.

Found 2026-12-23 by develop's CI: `tests/comptime.test.yo` did not compile.

## Reproducer

```yo
{ println } :: import("std/fmt");
SITE :: source_location();
main :: (fn() -> unit)({
  println((SITE.file == "main.yo").to_string());
});
export(main);
```

```text
error: used type '__yo_str' where arithmetic or pointer type is required
  yo_id_…((__yo_str)((&__yo_cptr_0)), …)
```

The same for any constant whose type is `&str` or `&(str, static)` (a field, an element, a `comptime` parameter) as a `&str` argument or an operand of `==`. A string literal and `S :: "abc"` have the type `comptime_string` and were right.

## Root cause

`_apply_ref_amp` (`src/codegen/exprs/other-fn-call.yo`) passes a lent constant as the address of its static object. A reference to an unsized type is a fat pair, and at a `&str` slot the argument is that pair, not an address of it. `_lent_constant_address` judged the constant's type `&str`, which is sized.

## Fix

A constant of fat reference type keeps its pair unless the slot is a reference to a reference (`&&str`, or `&T` at `T := &str`), where the lend is the address of the static object that holds the pair. Tests: `tests/constant-lend.test.yo`, the last two.
