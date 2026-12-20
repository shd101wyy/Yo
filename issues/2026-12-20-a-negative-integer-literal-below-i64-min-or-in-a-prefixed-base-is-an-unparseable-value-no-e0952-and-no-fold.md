# A negative integer literal below `i64.MIN`, or written with `0x`/`0o`/`0b`, folds to an unparseable `IntLit("-…")`: no E0952, an unknown value, and C that does not compile

**Severity:** S2 — a constant the manual allows (`-0x10`) is not a compile-time value, and `-<digits above 9223372036854775808>` is neither the E0952 the E0952 lane gives a positive literal above `u64.MAX` nor a fold: the program reaches the C compiler.

- Filed: 2026-12-20 (lane `v91-fix-comptime-wrap`, found while probing the edges of E0952 on its built stage 1).
- Status: open.

## Reproducer

`tmp/fixme.yo`, with the seed (v0.2.90) and with the E0952 stage 1 alike:

```yo
{ println } :: import("std/fmt");
{ System } :: import("std/heap/system");
global_allocator :: System;
a :: -0x10;
b :: (a + 1);
main :: (fn() -> unit)({
  println(&b);
});
export(main);
```

`yo compile tmp/fixme.yo --std-path ./std`:

```
tmp/fx.c:2530:78: error: use of undeclared identifier '__yo_v_b'
yo: error: compile: C compiler failed (exit 1) on tmp/fx.c
```

And with `x := -123456789012345678901234567890; println(&x);` (checked by `yo check`, no error):

```
tmp/fx.c:2530:23: error: integer literal is too large to be represented in any integer type
```

## Root cause

`src/evaluator/calls/function.yo`, the pre-fold of `-(IntLit)` (the comment "Pre-fold `-(IntLit)` to a comptime negative integer literal", near line 13208): it builds `neg_raw := "-" + <token text>` and stores it as `IntLit(neg_raw)` unchanged. It never goes through `evaluate_integer_literal`, so (1) a magnitude above `u64.MAX` never reaches the E0952 site, and `check_literal_fits` is a no-op for `comptime_int`; (2) `parse_raw_int` reads a leading `-` with `stripped.parse(i64)`, which is `None` for `-0x10` (the prefixed forms are tested only on a string that STARTS with `0x`) and for anything below `i64.MIN`, so every fold that reads the value (`b :: (a + 1)`) sees `None` and produces an unknown value.

## Expected

`-0x10` is the `comptime_int` -16. `-N` with N above 9223372036854775808 is `error[E0952]` (below the window `-9223372036854775808..=18446744073709551615`); `-9223372036854775808` stays accepted.

## Test

A row in `tests/comptime-overflow.test.yo` (`comptime_expect_error(neg_big :: -123456789012345678901234567890, "…")` and an accepted `-0x10`) fails before the fix and passes after; it lands with the fix.
