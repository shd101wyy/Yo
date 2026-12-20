# Should E0952's interim fold keep reading a pattern below zero as negative? It rejects `10000000000000000000 - 1000000000000000000` and passes `9223372036854775807 + 9223372036854775807 + 2`

**Kind:** design question — an open decision, not a defect. Filed 2026-12-20 (lane `v91-fix-comptime-wrap`), while self-checking that "no legal value is rejected".

## The question

The compiler's compile-time integer is an `i64` bit pattern: `10000000000000000000` is stored as `-8446744073709551616`, and nothing in the value says which of the two the user meant. The E0952 fold (`check_int_overflow`, `src/evaluator/builtins/comptime-numeric-fns.yo`) reads a pattern below zero as NEGATIVE, so on a result whose operands came from the `u64` half of the window it is wrong in both directions. Measured on the stage 1 built from `872b3ee924`:

- Rejected, though the true value is inside the window and the seed accepted it with the right value: `a :: (10000000000000000000 - 1000000000000000000);` is `error[E0952]: … -8446744073709551616 - 1000000000000000000 is below -9223372036854775808` (the true result is 9000000000000000000). `9223372036854775808 * 2` is also rejected, with a message that names `-9223372036854775808` (its true result 2^64 is rightly out of the window).
- Passed, though the true result is outside it: `(9223372036854775807 + 9223372036854775807 + 2)` is `0` (the intermediate 18446744073709551614 is stored as -2, and -2 + 2 is fine), and `(18446744073709551615 + 1)` is `0` (this one is documented in `tests/comptime-overflow.test.yo` as "the canonical signed reading").

Options:

- A. Keep the interim as landed: a pattern below zero is negative. Simple, never wraps a chain of positive operands in the `i64` half, documented ambiguity; rejects a legal `u64`-half difference and passes a `u64`-half chain that overflows.
- B. Accept when ANY consistent reading of the operands lands the true result in the window. Rejects only what no reading can hold; the second reproducer of the S1 (`10000000000000000000 + 10000000000000000000`) is then accepted again (read as 10000000000000000000 + -8446744073709551616 it is 1553255926290448384), which the brief requires to be an error.
- C. Carry the true value: a compile-time integer as decimal text or a sign plus `u64` magnitude (an `IntLit` already is a decimal string; only `parse_raw_int` narrows it). This is PROOF_KERNEL K1's `BigNat` and the real fix.

## Recommendation

A for v0.2.91 (the reproducers are errors, no silent wrap of an `i64`-half chain), the two limits written into the S1 doc's status, and C as the fix. B trades one wrong answer for another.
