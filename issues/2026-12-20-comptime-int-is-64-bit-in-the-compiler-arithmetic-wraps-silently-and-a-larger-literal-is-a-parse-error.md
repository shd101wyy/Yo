# `comptime_int` is 64 bits in the compiler though the manual says it is unbounded: arithmetic wraps silently and a larger literal is a parse error

**Severity:** S1 — silently wrong results: a constant folded at compile time from integers above 64 bits gets the low 64 bits of the true value and the program runs with it; no diagnostic names the wrap.

- Filed: 2026-12-20 (the coordinator, on the maintainer's word that `comptime_int` is unbounded by design, while reading [`PROOF_KERNEL`](../plans/backlog/PROOF_KERNEL.md) K1's brief — big naturals in std are what this needs).
- Status: open.

## Status

2026-12-20 (v0.2.91 lane `v91-fix-comptime-wrap`, branch `v0291/fix-comptime-wrap`): the silent half
is closed — a literal above 18446744073709551615 (decimal or prefixed) and a compile-time
`+`/`-`/`*` on `comptime_int` whose true result leaves
-9223372036854775808..=18446744073709551615 are now `error[E0952]`
(`E_COMPTIME_INT_ABOVE_64_BITS`), never a wrap; both reproducers of this doc report it, and every
result inside that window keeps the exact value it had before. This doc stays open: the real fix
removes the 64-bit bound itself — K1's `BigNat` under every compile-time integer — and with it the
negative-pattern reading ambiguity that `comptime_int_value_misfit` documents.

## What the manual promises

`docs/en-US/SYNTAX.md`, "Integer literals and compile-time integers": "An integer literal, a `::` constant and a folded constant expression have type `comptime_int`, which is unbounded. It takes a fixed-width type only when it enters a slot of that type … and it must fit that type". The maintainer confirmed the intent on 2026-12-20: `comptime_int` is unbounded.

## Symptom

Three programs, each on the v0.2.90 seed and on a stage 1 built from `feat/loop-clauses-in-the-head` `8568f354d4` (the same answers):

**A product folds to the low 64 bits, and the program prints it.** [`issues/repros/2026-12-20-comptime-int-arithmetic-wraps-silently.yo`](repros/2026-12-20-comptime-int-arithmetic-wraps-silently.yo):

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

**A literal above 64 bits is a parse error with no E-code.** [`issues/repros/2026-12-20-an-integer-literal-above-64-bits-is-a-parse-error.yo`](repros/2026-12-20-an-integer-literal-above-64-bits-is-a-parse-error.yo):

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

The real fix is [`PROOF_KERNEL`](../plans/backlog/PROOF_KERNEL.md) K1's big natural (`BigNat`, `std/big-nat.yo`) under every compile-time integer: the literal of any magnitude, the operators over its limbs, and the fit check into a fixed-width slot (`check_comptime_int_value_fits`, which exists) comparing against the slot's range. The compiler would then need `std/big-nat` at build time, which is why K1 comes first.

Until then one step closes the silent half: a compile-time operation whose true result does not fit 64 bits is an error (E1102's family, "the compile-time value … is above 64 bits, which the compiler cannot hold yet"), never a wrap, and a literal above 64 bits gets an E-code of its own instead of `Failed to parse integer literal`. Both stay honest to the manual once the manual says, until the real fix lands, that the compiler holds at most 64 bits and refuses more.

## Test

Rows in `tests/comptime-overflow.test.yo`: the three programs above as `comptime_expect_error` until the real fix lands, then as values (the product equals the digits `1219326311248285321112635269` read from text), each failing before its fix and passing after.
