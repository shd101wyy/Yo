# A discriminant above 32 bits is truncated on the MSVC ABI

**Severity:** S2. On `*-pc-windows-msvc` two variants whose discriminants agree in their low 32 bits have one tag, so a
`match` takes the wrong arm. No diagnostic of Yo says so. Such discriminants are rare.

- Filed: 2026-12-25 by the LLVM layout lane, beside
  `issues/fixed/2026-12-25-an-enum-with-a-discriminant-above-u32-is-sized-with-a-4-byte-tag.md`.
- Status: fixed 2026-12-30 (v0.2.99): the tag of such an enum is an `int64_t` on every target, and each variant a constant. Test: `tests/enum-wide-discriminant.test.yo`.
- Seen by reading the emitted C with clang 21 and `--target=x86_64-pc-windows-msvc`; not run on Windows.

## Reproducer

```yo
Code :: enum(A = 1, B = 4294967297);
```

The backend prints `typedef enum { …_A = 1, …_B = 4294967297 } …;`. On the MSVC ABI a C enum is always an `int`, so
`_B` is 1, and a `switch` over both is a duplicate `case`:

```text
warning: enumerator value is not representable in the underlying type 'int' [-Wmicrosoft-enum-value]
```

## Root cause

A discriminant is an `i64` in the language (`_evaluate_discriminant`, `src/evaluator/types/enum.yo`), while C11
requires an enumerator to fit `int`; every other target relies on a GNU extension that widens the enum.

## Fix

The tag does not need the discriminant's value in the general case: store the variant's index, or declare the tag as an
integer (`int64_t`) and the enumerators as constants, when a discriminant does not fit `int`. The size model
(`enum_tag_bytes`, `src/types/utils.yo`) and the layout engine (`ScalarTable.enums_widen`, `src/layout/layout.yo`) then
lose their per-target case.
