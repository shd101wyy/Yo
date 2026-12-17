# The default mode refutes `fmt/spec.yo`'s `spec_byte` for an index its trait does not bound

**Severity:** S3 — no wrong value: the index is checked at run time and panics out of bounds. `_SpecBytes.spec_byte`
states no `requires(i < self.spec_len())`, so in the default mode (`verify+` on every module, what S6a makes the
default) both impls are `refuted`, and `check ./std` fails on `std/fmt/spec.yo`. Its callers (`_scan_spec`) only read
indices below `spec_len()`.

Found 2026-12-16 by lane `v91-d14w` (DEFAULT_ON_VERIFICATION D17 census), with the stage 1 of `011ba0ca2` (base
`ad2f6e172`, the v0.2.90 integration chain) and Z3 5.1.0, in a copy of `std/` where every module carries
`pragma(Pragma.VerifyOrAssert);`. Not introduced by D17: a refutation is a solver verdict, which D17 does not change.
The same census found the five rotate helpers' `shift-in-width` refutations (`std/hash.yo`, `std/crypto/sha1.yo`,
`sha256.yo`, `sha512.yo`, `md5.yo`), which are already known
(`issues/2026-12-10-four-std-functions-fail-at-run-time-for-an-argument-their-contract-does-not-exclude.md`, "the
five rotate helpers ... already on the baseline").

## Reproducer

`tmp/fixme.yo`, the trait and the `str` impl as `std/fmt/spec.yo` writes them:

```yo
pragma(Pragma.VerifyOrAssert);

_SpecBytes :: trait(
  spec_len : (fn(self : &Self) -> usize),
  spec_byte : (fn(self : &Self, i : usize) -> u8)
);
impl(
  str,
  _SpecBytes(
    spec_len : (fn(self : &Self) -> usize)(self.len()),
    spec_byte : (fn(self : &Self, i : usize) -> u8)(self.as_bytes()(i))
  )
);
```

`yo check tmp/fixme.yo --std-path ./std` fails:

```text
  refuted  fn@tmp/fixme.yo:10 [verify+]
    fn@tmp/fixme.yo:10/index-in-bounds@11:57: REFUTED  counter-example: i = #xffffffffffffffff, self = (ByteStr_mk ((as const (Array (_ BitVec 64) (_ BitVec 8))) #x00) #xffffffffffffffff)
```

The `String` impl (`self.byte_at(i)`) refutes the same way in `std/fmt/spec.yo`.

## Root cause

The trait member is a partial operation with no stated domain. D11a (written specs are mandatory) and the S6a
whole-tree condition ("every module that `check ./std` reaches passes the lenient mode") both need it stated.

## Fix direction

Add `requires(i < self.spec_len())` to `_SpecBytes.spec_byte` (the impls inherit it), and prove `_scan_spec`'s calls
from its loop bounds. The test: `check` of a default-mode copy of `std/fmt/spec.yo` (or a fixture with this trait
and a bounded caller) reports both impls `ok`.

## Fix

Fixed on `v0291/s6a-tree` (v0.2.91, S6a's whole-tree condition). The trait member states its domain,
`spec_byte : (fn(self : &Self, i : usize, requires(i < self.spec_len())) -> u8)`, and both impls inherit it:
under `yo verify ./std/fmt/spec.yo` the `str` and `String` impls are `ok` (before: both `refuted`). A caller
outside the subset (the generic `_scan_spec` and `_decode_spec_at`) keeps the inherited entry check.

Verified: `yo verify ./std/fmt/spec.yo --std-path ./std` reports no refutation; `tests/format-specs.test.yo`,
`tests/template-string-specs.test.yo` and `tests/fmt-display.test.yo` pass.

No `tests/` case: the guard is `check ./std` in the default mode, which S6a makes CI's.
