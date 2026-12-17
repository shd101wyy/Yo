# No integer type implements `TryFrom` or `TryInto`: the only narrowing a program can write is the silent `u8(x)`

**Severity:** S2 — a checked narrowing, the one integer conversion whose failure must be representable, does not exist, so a program that wants "300 does not fit in a `u8`" has no std call that says it.

- Filed: 2026-12-16 from the language-feature gap audit (G4, N9).
- Status: fixed 2026-12-17 (`v0291/std-filler`, v0.2.91).
- No duplicate: `TryFrom` appears in `issues/` only in unrelated docs.
- Planned and never built: `plans/backlog/ADA_SPARK_LESSONS.md` §4 item 2 ("Checked narrowing: std `TryFrom` impls for narrowing pairs, `x.narrow(u8)`, `x.truncate(u8)`", effort S, std only), scheduled for v0.2.75; it has no `plans/ROADMAP.md` line. The question it asked for, whether `u8(x)` itself should trap, is `issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md`.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  n := i32(300);
  r := u8.try_from(n);
  assert(r.is_err(), "300 does not fit u8");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std`, tree binary `yo 0.2.89` (`75fb98bd8`) over the std of `92858b5c8`, 2026-12-16:

```text
error[E0610]: No method "try_from" on u8: the type has no field or method with that name.
   --> tmp/fixme.yo:10:10
   |
10 |   r := u8.try_from(n);
   |          ^
```

## Root cause

The prelude declares the traits and comments the intent, then defines only the widening `From` impls (`std/prelude.yo`, the line "(Narrowing stays with TryFrom, where failure is representable.)" above `impl(i16, From(i8)(…))`; `TryFrom` itself is at `TryFrom :: (fn(comptime(Source) : Type) -> comptime(Trait))(`). A grep for `TryFrom(` finds no `impl` under `std/`. Per ADA_SPARK §4 item 2 the measured behaviour of the unchecked form is `u8(i32(300))` giving 44 (`docs/en-US/SYNTAX.md` "Arithmetic and Failure Semantics" says so; it was not run here).

## Fix shape

`TryFrom` and `TryInto` impls for every narrowing and sign-changing integer pair, and the methods ADA_SPARK §4 item 2 names: `x.narrow(T)` traps when the value does not fit, `x.truncate(T)` is today's behaviour spelled out. All std; no evaluator change. The `Error` type each impl names (`TryFrom` has an `Error : Type` member) is the fix's choice.

## Test

Lands with the fix: `tests/integer-try-from.test.yo` (a new file, named by the fix): every impl on its boundary values (`i32 -> u8` at -1, 0, 255, 256; `u64 -> i64` at `i64.MAX` and `i64.MAX + 1`), `try_into` through the `TryInto` direction, and `truncate` equal to the current `T(x)`. `narrow` out of range is a `tests/cli-cases/` trap golden.

## Fix

Fixed 2026-12-17 by `v0291/std-filler` (v0.2.91): `TryFrom` and `TryInto` for every ordered pair of the ten integer
types, failing with `TryFromIntError` (`Display`, `Debug`, `Error`, so `try` passes it on). The spellings are
`u8.try_from(n)`, `n.try_into(u8)` and `(u8 <: TryFrom(i32)).try_from(n)`. They are two blanket trait impls plus
generic inherent `try_from`/`try_into` on the integers, with one range check through a private `_IntWiden` trait.
`docs/{en-US,zh-CN}/SYNTAX.md` name them beside `u8(x)`.

Tests: `tests/integer-try-from.test.yo` (`i32 -> u8` at its boundaries, `u64 -> i64` at `i64.MAX`, the sign rule,
signed narrowing at the minimum and maximum, widening and the identity, the error's traits, `try`, and a generic
`T <: TryFrom(i32)` bound).

Not part of this fix: ADA_SPARK §4 item 2's `x.narrow(T)` and `x.truncate(T)`, which wait for
`issues/questions/2026-12-16-should-integer-narrowing-trap-instead-of-truncate.md`.
