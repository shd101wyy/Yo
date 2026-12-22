# `comptime_int` is 64 bits in the compiler though the manual says it is unbounded: arithmetic wraps silently and a larger literal is a parse error

**Severity:** S2 — a compile-time integer outside -9223372036854775808..=18446744073709551615 is refused (E0952) where the manual promises an unbounded `comptime_int`. It was S1 (silently wrong results: the low 64 bits of the true value) until VERDICTS-124 (2026-12-21) made every fold inside the window exact and every fold outside it an error.

- Filed: 2026-12-20 (the coordinator, on the maintainer's word that `comptime_int` is unbounded by design, while reading [`PROOF_KERNEL`](../../plans/backlog/PROOF_KERNEL.md) K1's brief — big naturals in std are what this needs).
- Status: fixed 2026-12-21 on `v0292/comptime-int` ([`VERDICTS-126`](../../plans/verdicts/VERDICTS-126-comptime-int-unbounded.md)), stacked on PROOF_KERNEL K1.

## Status

2026-12-21 (`v0292/comptime-int`, [`VERDICTS-126`](../../plans/verdicts/VERDICTS-126-comptime-int-unbounded.md)): **fixed.** A `comptime_int` is exact at any size: every fold computes on K1's `BigNat` and a sign, a literal of any width is read whole, a value with no 64-bit reading fits no fixed-width type (E1102), an integer above a float's largest finite value fits no float (E1102), and the compiler's one bound is a magnitude of 2^65536 or more (E0952, re-titled). The rows below are values in `tests/comptime-overflow.test.yo`.

2026-12-21 (v0.2.91, `v0291/fix-comptime-wrap`, [`VERDICTS-124`](../../plans/verdicts/VERDICTS-124-comptime-int-true-sign.md)): inside `-9223372036854775808..=18446744073709551615` a compile-time integer is exact. A `comptime_int` keeps its true decimal text; every fold (`+ - * / %`, unary `-`, the shifts, the bitwise operators, the comparisons) is computed on sign and magnitude; a literal of either sign or a fold whose true value leaves the window is `error[E0952]`; a typed slot checks the true sign (a negative is refused by `u64`/`usize`, a value above `i64.MAX` by `i64`). No known fold returns a value other than the true one. Open, for K1's `BigNat`: the bound itself (a true value outside the window is refused, not computed), and no wrong-value reader left by the audit: every reader of an `IntLit` text outside the fold either reads the 64-bit pattern through `parse_raw_int` (the same bits as before) or ends in an error or an unknown value for a `comptime_int` above `i64.MAX`. The audit fixed, in the same change, the readers that defaulted or kept the pattern: `comptime_str.slice`'s start (fell back to 0) and `__yo_comptime_list_get`'s index read through `parse_raw_int`; an enum discriminant above `i64.MAX` is E1102 (`issues/fixed/2026-12-21-an-enum-discriminant-above-i64-max-is-stored-as-its-negative-pattern.md`); a typed `u64` crossing into a float or `comptime_int` reads unsigned (`issues/fixed/2026-12-21-f64-of-a-typed-u64-above-i64-max-folds-to-a-negative-float.md`). The untyped shift and bitwise operators resolve to `i32`'s impls, so they refuse a value outside `i32` rather than fold it (`issues/questions/2026-12-21-should-comptime-int-implement-the-shift-and-bitwise-operators.md`). Re-triaged S1 → S2 in the same change: what remains is a loud refusal.

2026-12-20 (the first step, same branch): a literal above 18446744073709551615 and a `comptime_int` `+`/`-`/`*` whose true result leaves the window became `error[E0952]`, on the `i64`-pattern reading that VERDICTS-124 replaced.

## What the manual promises

`docs/en-US/SYNTAX.md`, "Integer literals and compile-time integers": "An integer literal, a `::` constant and a folded constant expression have type `comptime_int`, which is unbounded. It takes a fixed-width type only when it enters a slot of that type … and it must fit that type". The maintainer confirmed the intent on 2026-12-20: `comptime_int` is unbounded.

## Symptom

Three programs, each on the v0.2.90 seed and on a stage 1 built from `feat/loop-clauses-in-the-head` `8568f354d4` (the same answers):

**A product folds to the low 64 bits, and the program prints it.** [`issues/repros/2026-12-20-comptime-int-arithmetic-wraps-silently.yo`](../repros/2026-12-20-comptime-int-arithmetic-wraps-silently.yo):

```text
$ yo compile issues/repros/2026-12-20-comptime-int-arithmetic-wraps-silently.yo --std-path ./std -o /tmp/wrap && /tmp/wrap
w as i64 = -4036030183309260923
```

`1234567890123456789 * 987654321` is `1219326311248285321112635269`; `-4036030183309260923` is its low 64 bits read as a signed integer. There is no error: `w` is `comptime_int`, its slot is `i64`, and the value fits.

**A sum wraps the same way, and the diagnostic that follows reports the wrapped number.**

```text
$ yo compile tmp/sum.yo --std-path ./std -o /tmp/sum      # y :: (10000000000000000000 + 10000000000000000000); println(`y = ${y}`)
error[E1102]: Integer overflow: the compile-time value 1553255926290448384 does not fit in i32 (-2147483648..=2147483647)
```

The sum is `20000000000000000000`; `1553255926290448384` is it modulo 2^64.

**A literal above 64 bits is a parse error with no E-code.** [`issues/repros/2026-12-20-an-integer-literal-above-64-bits-is-a-parse-error.yo`](../repros/2026-12-20-an-integer-literal-above-64-bits-is-a-parse-error.yo):

```text
$ yo compile issues/repros/2026-12-20-an-integer-literal-above-64-bits-is-a-parse-error.yo --std-path ./std -o /tmp/big
error: Failed to parse integer literal: 123456789012345678901234567890
  --> issues/repros/2026-12-20-an-integer-literal-above-64-bits-is-a-parse-error.yo:1:6
  |
1 | x :: 123456789012345678901234567890;
  |      ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
```

The comment on that error's branch reads `// unreachable`.

## Root cause

Read in the tree, not inferred:

- **A literal is parsed into 64 bits.** `evaluate_integer_literal` (`src/evaluator/values/integer.yo:128`) says `// Parse to i64, normalize to decimal string` and calls `parse_raw_int` (`src/utils.yo:1344`), whose own comment states the limit: it "parses the magnitude as a `u64` and reinterprets it … and `.None` beyond it (no integer type can hold that, and every caller treats `.None` as 'not representable')". The value is then kept as decimal text (`EvalValueNode.IntLit(raw)`, `integer.yo:196`): the representation can hold any number; the operations cannot.
- **Compile-time arithmetic is `i64` arithmetic.** `src/evaluator/builtins/comptime-numeric-fns.yo` is the home of the compile-time numeric builtins and works in `i64` (for example `:123`, on an `Rc(.ComptimeInt)` operand: `i64(0).wrapping_sub(n.wrapping_add(i64(1)))`). The fold of `+` and `*` on two comptime integers reads each through the same 64-bit parse, so the result is the true value modulo 2^64; the fixing lane names that site (the files that test `is_comptime_int_type` are `src/evaluator/calls/numeric-type.yo`, `src/evaluator/calls/function.yo` and `src/evaluator/exprs/assignment.yo`).
- **The tree says so in one place.** `tests/comptime-overflow.test.yo:5–14`: "The bootstrap carries comptime integers as `i64` rather than a bignum … `comptime_int` itself is unbounded and is deliberately NOT range-checked." The second half is the bug: not range-checked means wrapped, with nothing reported.

## Fix shape

The real fix is [`PROOF_KERNEL`](../../plans/backlog/PROOF_KERNEL.md) K1's big natural (`BigNat`, `std/big-nat.yo`) under every compile-time integer: the literal of any magnitude, the operators over its limbs, and the fit check into a fixed-width slot (`check_comptime_int_value_fits`, which exists) comparing against the slot's range. The compiler would then need `std/big-nat` at build time, which is why K1 comes first.

Until then one step closes the silent half: a compile-time operation whose true result does not fit 64 bits is an error (E1102's family, "the compile-time value … is above 64 bits, which the compiler cannot hold yet"), never a wrap, and a literal above 64 bits gets an E-code of its own instead of `Failed to parse integer literal`. Both stay honest to the manual once the manual says, until the real fix lands, that the compiler holds at most 64 bits and refuses more.

## Test

Rows in `tests/comptime-overflow.test.yo`: the three programs above as `comptime_expect_error` until the real fix lands, then as values (the product equals the digits `1219326311248285321112635269` read from text), each failing before its fix and passing after.
