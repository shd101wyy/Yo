# Importing `std/big-nat` refuses the other `try_from` calls of the integers

**Severity:** S2: a program that imports `std/big-nat` cannot write `u8.try_from(n)` or `n.try_into(u8)` for an integer `n`.
`(u8 <: TryFrom(i32)).try_from(n)` still works.

- Filed: 2026-12-25, found when all language tests were checked in one process beside
  `2026-12-25-a-parameter-built-over-a-type-variable-accepts-an-argument-of-any-type` (`issues/fixed/`). A compiler built from
  `develop` before that change gives the same error.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ BigNat } :: import("std/big-nat");
main :: (fn() -> unit)({
  println(&u8.try_from(i32(300)).is_err());
  println(&u8.try_from(BigNat.from(u64(5))).is_ok());
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types:
Expected: "BigNat"
Given: "i32"
  --> tf.yo:4:24
  |
4 |   println(&u8.try_from(i32(300)).is_err());
  |                        ^^^
```

Expected: `true` twice. Without the import the first line prints `true`. With it, `i32(300).try_into(u8)` is refused too: E0610
"every overload candidate was rejected, and the closest one failed with: Value mismatch for parameter "_To"".

## Root cause (not traced to the end)

`u8.try_from(n)` is the generic inherent method of the integers (`std/prelude.yo`, "The spellings a program writes"), which
stands for the `TryFrom` impls between them. `std/big-nat.yo` writes `impl(u8, TryFrom(BigNat)(…))`, a trait impl for the
concrete `u8`, and its `try_from` is then the one the name finds; the argument's type is not used to choose between the two.

## Test

The reproducer, and the same with each of the types `std/big-nat.yo` converts to.
