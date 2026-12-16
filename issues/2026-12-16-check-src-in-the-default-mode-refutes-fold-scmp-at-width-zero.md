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
