# Should `comptime_int` implement `<<`, `>>`, `&`, `|`, `^` and `~`? Today an untyped constant's shift or bitwise operation is `i32`'s

**Kind:** design question — decided and built. Filed 2026-12-21 (lane `v91-fix-comptime-wrap`, while implementing [`VERDICTS-124`](../../plans/verdicts/VERDICTS-124-comptime-int-true-sign.md)).

## The question

`std/prelude.yo` gives `comptime_int` the compile-time traits for `+ - * / %`, unary `-`, `==`/`!=` and the orderings (`ComptimeAdd` … `ComptimeOrd`), and none for `ComptimeShl`, `ComptimeShr`, `ComptimeBitAnd`, `ComptimeBitOr`, `ComptimeBitXor` or `ComptimeBitNot`, though those traits exist and every fixed-width integer implements them. An operator on two untyped constants therefore resolves to `i32`'s impl, and the constants are converted to `i32` first. Measured on the stage 1 of `872b3ee924` (the first E0952 step), one row per file through `yo test`:

```yo ignore
x :: (1 << 63);                              // error[E1102]: … shift count 63 is out of range for i32 (0..32)
y :: (10000000000000000000 | 1);             // error[E1102]: the compile-time value … does not fit in i32
z :: (10000000000000000000 >> 1);            // error[E1102]: … does not fit in i32
```

and `(-7 >> 1) == -4`, `~(-1) == 0` hold because `i32` computes them. So `comptime_int`, which the manual calls unbounded, is a 32-bit integer for these six operators. VERDICTS-124 made the `comptime_int` fold exact on its true sign for all of them (`evaluate_yo_comptime_numeric_functions`, `src/evaluator/builtins/comptime-numeric-fns.yo`); the builtins `__yo_comptime_int_shl` … `__yo_comptime_int_bit_not` reach it, the operators do not. Since VERDICTS-124 none of this yields a wrong value: a value outside `i32` is refused (`(18446744073709551615 & 255)` is E1102 "the compile-time value 18446744073709551615 does not fit in i32" on the stage 1 of `e67b6dc01a`). Before it, a value above `i64.MAX` whose `i64` pattern fits `i32` was converted as that pattern: the same row folded `-1 & 255` and passed on `872b3ee924`.

Options:

- A. Leave it: shift and bitwise operators on untyped constants are `i32`'s. A program writes a typed operand (`u64(1) << 63`).
- B. Add the six impls to the prelude for `comptime_int`, each calling its `__yo_comptime_int_*` builtin, as the arithmetic ones do. `X :: (1 << 40)` becomes the constant 1099511627776. The meaning of an existing untyped constant changes where `i32` wrapped or refused: `F :: (1 << 31)` is `-2147483648` today and would be `2147483648`, which an `i32` slot then refuses with E1102.

## Recommendation

B, in v0.2.92 beside K1 (which replaces the magnitude under these folds anyway), with a count first: `grep` the tree for untyped constants whose shift or bitwise result leaves `i32` (`std/`, `src/`, `tests/`, `docs/`), since each becomes a typed operand or a different value. The seed reads the new impls already: the builtins are dispatched by name prefix (`__yo_comptime_int_`).

## Verdict

2026-12-21, [`VERDICTS-126`](../../plans/verdicts/VERDICTS-126-comptime-int-unbounded.md) §3 Q3: **B, in its own lane**, stacked directly on `v0292/comptime-int` (which makes the `__yo_comptime_int_*` folds exact at any size) and shipped in the same release.

Built 2026-12-22 on `v0292/comptime-bitwise`: `std/prelude.yo` gives `comptime_int` the six impls. `src/` and `std/` rely on no untyped shift or bitwise fold outside -2^63..=2^64-1 until `SEED_VERSION` moves (`plans/backlog/SEED_VERSION_AUTOMATION.md`). An untyped left operand beside a TYPED count (`1 << u32(4)`) is still an `i32`, on constants as at run time. The impls exposed a wrong value older than they are, fixed in the same lane: `issues/fixed/2026-12-22-an-operator-on-an-untyped-constant-and-a-typed-i32-folds-through-another-overload-and-skips-the-i32-overflow-check.md`.

Tests: `tests/comptime-overflow.test.yo` (every shift and bitwise row there is written with the operators).
