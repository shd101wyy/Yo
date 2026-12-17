# `check ./src` in the default mode refutes `_fold_scmp` at width zero

**Severity:** S3 — with every module of `src/` under `pragma(Pragma.VerifyOrAssert);` (the default mode S6a makes), `yo check ./src` fails on one function, so S6a's whole-tree condition does not hold for `src/` today.

Found 2026-12-16 by lane `v90-seb`, measuring G3 on `check ./src` in the default mode
(`scripts/verify-overhead-g3.sh --scope src`, DEFAULT_ON_VERIFICATION §4), on `v0290/seb` `a4b64c161` (develop
`e30f2e4ba` plus SE Generation B and the check-target fix) with Z3 5.1.0.

## Reproducer

```bash
YO=<stage 1> bash scripts/verify-overhead-g3.sh --scope src --no-gate --keep-going --out yo-out/g3-src
```

The `cold` run (`yo-out/g3-src/cold.log`) ends with `check: 267/268 file(s) passed` and reports:

```text
  refuted  fn@verified/src/verifier/vc.yo:1245 [verify+]
    fn@verified/src/verifier/vc.yo:1245/shift-in-width@1247:13: REFUTED  counter-example: w = #x0000000000000000
    fn@verified/src/verifier/vc.yo:1245/shift-in-width@1248:13: REFUTED  counter-example: w = #x0000000000000000 (cached)
```

## Root cause

`_fold_scmp` (`src/verifier/vc.yo`, the signed comparison of the literal-construction folding) shifts by
`w - usize(1)`. Nothing states that `w` is a bit width of at least 1, so at `w == 0` the shift amount is out
of range, and the automatic `shift-in-width` obligation is refuted. Its callers (`_fold_bv_op`, the
`.BvSlt`… arms) pass the operand's bitvector width, which is never 0, so no run reaches it; the function
lacks the `requires` that says so. A refuted obligation fails every mode (D6, D13), so the default mode fails
`check ./src` on it.

## Fix direction

`requires((w >= usize(1)) && (w <= usize(64)))` on `_fold_scmp` (and the same look at `_fold_mask`'s
callers), proved at its call sites from the operand's width; or a `cond` guard for `w == 0`. Either belongs to
S6a's whole-tree condition (every module that `check ./src` reaches passes the lenient mode), which the
`--scope src` run of `scripts/verify-overhead-g3.sh --keep-going` re-derives.

## Fix

Fixed on `v0291/s2-verifier` (v0.2.91). `_fold_scmp` states its width, `requires((w >= usize(1)) && (w <=
usize(64)))`, so the sign-bit shift `w - 1` is below 64; its only caller, `_fold_cmp`, already left a zero
width symbolic and now leaves a width above 64 symbolic too (a literal's value is a `u64`, so the sign-bit
rule cannot read a wider one). Under `verify+` both shift obligations are proved, and the call-site
`requires` is proved where the caller is in the subset and is a run-time check where it is not.

Verified with the reproducer narrowed to the one module (the G3 copy of `src/` and `std/`, with
`pragma(Pragma.VerifyOrAssert);` put at the top of `src/verifier/vc.yo` only, then `yo check
<copy>/src/verifier/vc.yo --std-path <copy>/std`): on the base `06323fc7f` the function is `refuted` at
`w = #x0000000000000000` and the check fails; with the fix it is `ok` (2 obligations proved) and the check
passes.

No `tests/` case: the obligation is on a function of `src/verifier/vc.yo`, and proving it means evaluating
that module, which pulls in most of the compiler (about 13 minutes on a loaded box), too heavy for a test
file. The guard is `check ./src` in the default mode, which S6a makes CI's (DEFAULT_ON_VERIFICATION §4, the
whole-tree condition), and meanwhile `scripts/verify-overhead-g3.sh --scope src --keep-going`.
