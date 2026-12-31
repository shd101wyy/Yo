# VERDICTS-124 — until K1, a `comptime_int` carries its true sign and folds exactly inside -2^63..=2^64-1 (design advisor Fable, 2026-12-20)

Status: **Adopted 2026-12-20 by the coordinator, under the maintainer's standing delegation to Fable. Landed in v0.2.91** on `v0291/fix-comptime-wrap`, with the S2 it depends on. The registry row is `VERDICTS-124.comptime-int-interim-window` in `plans/DECISIONS.tsv`. It answers `issues/fixed/2026-12-20-the-64-bit-comptime-container-cannot-tell-a-u64-above-i64-max-from-a-negative-so-e0952-rejects-a-legal-difference-and-passes-a-wrapped-chain.md` and is the interim step of `issues/fixed/2026-12-20-comptime-int-is-64-bit-in-the-compiler-arithmetic-wraps-silently-and-a-larger-literal-is-a-parse-error.md` (S1), whose real fix stays PROOF_KERNEL K1's `BigNat`.

Fact base: `v0291/fix-comptime-wrap` at `7f2dcf48cd` (the first E0952 step). Every "before" below was read from the code by the advisor and run by the lane on that branch's stage 1 (`872b3ee924`).

## The question

The first E0952 step kept the compiler's 64-bit container for a compile-time integer: the `IntLit` text was the value's `i64` bit pattern, so `10000000000000000000` was stored as `-8446744073709551616`, and nothing in the value said which of the two the program meant. The fold read a pattern below zero as negative. On values from the `u64` half of the window it was then wrong both ways: it refused `10000000000000000000 - 1000000000000000000` (true value 9000000000000000000) and folded `9223372036854775807 + 9223372036854775807 + 2` and `18446744073709551615 + 1` to `0`. The question doc offered three answers: A, keep the interim (a pattern below zero is negative); B, accept whenever some reading of the operands fits; C, carry the true value, which is K1.

## Ruling

**Option D. Not A, B or C.**

1. **A `comptime_int` `IntLit` carries the canonical decimal text of its TRUE value**: no prefix, no `_`, no `-0`, and a `-` only on a true negative. The container already is text (`EvalValueNode.IntLit(raw)`); the sign was lost at one line of `evaluate_integer_literal`, which now writes `u64(parsed).to_string()` for a `comptime_int`. A fixed-width integer keeps the `i64` pattern text it has always had.
2. **The window stays -9223372036854775808..=18446744073709551615.** Every in-window value still has the 64-bit pattern `parse_raw_int` returns for it, positive or negative spelling alike, so the pattern readers outside the fold read the same bits as before.
3. **Every `comptime_int` fold is computed on a sign and a `u64` magnitude, and a true result outside the window is `error[E0952]`.** `+ - * / %`, unary `-` and the comparisons are exact. The shifts and the bitwise operators are exact too (the ruling allowed them to refuse an operand above `i64.MAX`; the lane did not need to); their `__yo_comptime_int_*` builtins reach the fold, while the operators on untyped literals resolve to `i32`'s impls, because the prelude gives `comptime_int` none (the audit below). The table is §3 of the ruling: `sub` is `add` with `b`'s sign flipped, and a mixed-sign difference can leave the window now (`0 - 9223372036854775809`); a quotient is truncated and negative only when non-zero; a remainder takes the dividend's sign; `>>` floors; `<<` is refused when the shifted magnitude does not shift back; `& | ^` work in 65-bit two's complement. `1 << 63`, `-(-9223372036854775808)` and `-9223372036854775808 / -1` are legal now; `18446744073709551615 / -1` is E0952.
4. **A typed slot checks the true sign.** The arm of `comptime_int_value_misfit` that accepted any negative text into a 64-bit unsigned slot ("one ambiguity is left open on purpose") is deleted: `u64(0 - 1)` and `u64(f64(-5.0))` are E1102, and so is `i64(10000000000000000000)`, which the pattern text let through as a negative.
5. **An explicit cast re-encodes at the crossing.** A fixed-width integer target takes the pattern text (`u64(18446744073709551615)` holds `-1`, byte for byte as before), a `comptime_int` target from a 64-bit unsigned source takes the unsigned text, and a float target takes the text as it is (the true text is now the right float: `f64(10000000000000000000)` was negative).
6. **The negative-literal pre-fold reads its magnitude like a positive literal** and stores canonical text (`-0x10` is `-16`, `-1_000` is `-1000`, `-0` is `0`). A magnitude above `u64.MAX`, or above 2^63 for a `comptime_int`, is E0952. Under the true-sign text its old output (`"-" + token text`) would have been non-canonical input to every fold, so this fix (an S2 of its own) is a precondition of the ruling and lands with it.
7. **The verifier reads an `IntLit` through `parse_raw_int`** (`_int_lit_bits`, `src/verifier/vc.yo`), which reads both spellings; `i64.from_str_radix` gave no literal term for a text above `i64.MAX`.

## Decisive reasons

- **A was too narrow.** On a `comptime_int` operand above `i64.MAX`, `/`, `%`, the ordering comparisons, `>>`, `==` (`18446744073709551615 == -1` was true) and unary `-` all took the signed path, not only the two rows the question named, and three more holes sat at the slot check (fact 2 of the ruling).
- **B re-accepts the S1's own second reproducer** (`10000000000000000000 + 10000000000000000000`, read as one positive and one negative).
- **C is K1** (`v0292/k1`, unmerged, v0.2.92). D builds the seam K1 needs: K1 swaps the `u64` magnitude for a `BigNat` and deletes the window check.
- **D is monotone over what landed.** A `comptime_int` producer the lane missed yields a negative-pattern text, which D reads as a true negative, which is exactly A's behaviour for that value.
- **Nothing in the tree relied on the deleted arm**: no literal spells the negative-into-unsigned idiom in `std`, `src` or `tests` (two hits of the ruling's grep, both comments), and `check ./src` and `check ./std` pass after the deletion.

## The other side

- The interim keeps two spellings of one `u64` value: a `u64` slot filled by implicit coercion from an untyped `comptime_int` above `i64.MAX` (`X :: 18446744073709551615; (b : u64) = X`) holds the unsigned text, a cast or a typed fold the pattern text. Pattern readers and codegen are indifferent; text identity (generic value arguments, `src/value.yo`'s `IntLit` equality) may see two keys for one value. It was already so through a float-to-integer cast; K1 unifies.
- A shift count of 64 or more on a `comptime_int` keeps its "out of range for comptime_int (0..64)" error. An error, not a wrong value.
- The bound itself: a true value outside the window is refused, not computed, until K1.

## The reader audit

The ruling asked for a by-reading audit of the readers of `IntLit` text outside the fold, for a `comptime_int` above `i64.MAX`, each classed as an error or a wrong value; the lane ran a probe for each doubt on the stage 1 before and after (`~/Workspace/Yo-wt/v91-fix-comptime-wrap-logs/rows-before`, `rows-after`).

- **The `parse_raw_int` readers** (`src/pattern.yo` `_int_key`, `evaluator/types/array.yo`, `values/impl.yo`, `calls/function.yo`'s array-length rebinding, `exprs/assignment.yo`, `codegen/exprs/rc-fns.yo`, `verifier/vc.yo`) read the same 64 bits as before.
- **The `.parse(i64)` index readers** (`comptime-index-fns.yo`, `index-trait.yo`, `property-access.yo`) end in an error, or decline a compile-time range, for such a text. Two defaulted instead and now read through `parse_raw_int`, so they keep the bits they had: `__yo_comptime_string_slice` (`comptime_str.slice`), whose start fell back to 0, and `__yo_comptime_list_get`, whose index fell back to an unknown value.
- **An enum discriminant** (`evaluator/types/enum.yo`) took any `comptime_int` and stored its pattern: `A = 10000000000000000000` read back as `-8446744073709551616` through `i64(E.A)`. It is now E1102 (`issues/fixed/2026-12-21-an-enum-discriminant-above-i64-max-is-stored-as-its-negative-pattern.md`).
- **A typed `u64` crossing into a float or `comptime_int`** (`calls/numeric-type.yo`) copied its pattern text: `f64(u64(18446744073709551615))` folded to `-1.0`. The re-encode of ruling 5 now covers those targets (`issues/fixed/2026-12-21-f64-of-a-typed-u64-above-i64-max-folds-to-a-negative-float.md`).
- **Fixed by the ruling itself:** a constant above `i64.MAX` used as a `match` pattern or an `==` operand against an `i64` was converted as its pattern (a run-time `i64` holding `-8446744073709551616` matched `10000000000000000000`); with the true text the slot check refuses it. An untyped shift or bitwise operator resolves to `i32`'s impl and so converted a value above `i64.MAX` whose pattern fits `i32` (`18446744073709551615 & 255` folded `-1 & 255`); it is E1102 now. Whether `comptime_int` should implement those operators is `issues/fixed/2026-12-21-should-comptime-int-implement-the-shift-and-bitwise-operators.md`.
- **Not a `comptime_int` reader, filed:** a conversion between typed integers does not truncate at compile time (`u8(i32(300)) == u8(44)` is false in `comptime_assert`; ruling §9): `issues/fixed/2026-12-21-a-typed-integer-conversion-does-not-truncate-at-compile-time.md`.

## Fallback (not taken)

Had the branch not been ready by the end of 2026-12-26, it would have merged as A with the `mixed_sign == 0` row deleted (a test must not pin a wrong value) and both limits written into the S1 status, and the S2 would have gone in its own PR.
