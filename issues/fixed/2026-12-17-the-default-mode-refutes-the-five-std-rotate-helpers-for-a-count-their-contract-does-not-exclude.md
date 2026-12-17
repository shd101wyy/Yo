# The default mode refutes the five std rotate helpers for a count their contract does not exclude

**Severity:** S3 — no wrong value: a rotation count of 0 or of the width or more is a shift by the full width,
which the run-time `shift-in-width` guard stops with a panic, and every caller passes a count inside the range.
The helpers state no `requires`, so in the default mode (`verify+` on every module, what S6a makes the default)
each is `refuted`, and `check ./std` fails on `std/hash.yo` and the four `std/crypto` digests.

Found 2026-12-17 by lane `v91-s6a-tree` (the census of S6a's whole-tree condition), on `integ/v0291`
`cc54f9fd18` with its stage 1 and Z3 5.1.0. Known since VERDICTS-104 ("all five are rotate helpers with an
unconstrained shift") and named in `issues/2026-12-10-four-std-functions-fail-at-run-time-for-an-argument-their-contract-does-not-exclude.md`,
without a doc of their own.

## Reproducer

`yo verify` runs a module with no pragma in `verify+`:

```bash
yo verify ./std/hash.yo --std-path ./std
```

```text
  refuted  fn@std/hash.yo:65 [verify+]
    fn@std/hash.yo:65/shift-in-width@66:45: REFUTED  counter-example: n = #x0000000000000040
    fn@std/hash.yo:65/shift-in-width@66:56: REFUTED  counter-example: n = #x0000000000000041
```

The same for `_rotl32` in `std/crypto/sha1.yo` and `std/crypto/md5.yo`, `_rotr32` in `std/crypto/sha256.yo` and
`_rotr64` in `std/crypto/sha512.yo` (counter-examples `n = 32` / `n = 33`, `n = 64` / `n = 65`).

## Root cause

Each helper is `(x << n) | (x >> (W - n))` with no stated domain for `n`. Both shifts are in range only for
`0 < n < W`. The callers pass constants inside it (SipHash's 13, 16, 17, 21, 32; the SHA round constants) or
md5's `_S` table (4 to 23), so no run reaches the panic; the contract does not say so. A refuted automatic
obligation fails `verify+` today, and D11a (written specs are mandatory) asks for the `requires` in any case.

## Fix

Each helper states its domain: `requires((n > u64(0)) && (n < u64(64)))` for the 64-bit pair,
`requires((n > u32(0)) && (n < u32(32)))` for the 32-bit three. Both shift obligations are then proved, and the
helpers are `ok` under `yo verify`. A caller in the subset proves its call; one outside it keeps the entry
check, which a constant argument folds away in the C compiler.

Verified: `yo verify <file> --std-path ./std` on each of the five modules reports no refutation (before: one
`refuted` function each); `tests/hash.test.yo`, `tests/crypto/{md5,sha256,digest}.test.yo` and
`tests/collections/hash-map.test.yo` pass.

No `tests/` case: the obligation is on private std helpers, and the guard is `check ./std` in the default mode,
which S6a makes CI's (DEFAULT_ON_VERIFICATION, the whole-tree condition).
