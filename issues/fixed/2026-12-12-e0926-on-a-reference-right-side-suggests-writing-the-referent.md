# E0926 on `r = f(..)` with a reference result says to write the referent

**Severity:** S3 (a correct program is rejected, and the help produces a different program that can compile).

**Status:** FIXED (branch `v0289/p1b`, 2026-12-12). Found by VERDICTS-117 (F1, F5, F7; "Found while probing" 3) on
develop `73b10808a` and `yo 0.2.87`.

## The repro

```yo
{ println } :: import("std/fmt");
get :: (fn(a : &i64) -> &i64)(a);
main :: (fn() -> unit)({
  x := i64(5);
  mut(y) := i64(6);
  mut(r) := &x;
  r = get(&y);
  println(`${r.*}`);
});
export(main);
```

```text
error[E0926]: `r` is a reference (`&i64`): writing the value it refers to is spelled `r.* = …`
help: write `r.* = …`; `r = &place` re-points the reference
```

Following the help gives `r.* = get(&y)` on a `&mut` `r`, which compiles and copies `y` over `r`'s old target
instead of re-pointing `r` (VERDICTS-117 F5, probe `d3`); on a move-only pointee it is E0901 (`b3`). The same E0926
answered `r = cond(c => &z, true => &x)`, `r = { s := get(&z); s }` and `r = ident(&y)`, and `a = f(b)` on a reference
parameter `a`.

## Root cause

`=` on a reference binding admitted two right-side forms by syntax, `r = &place` and `r = other_ref`
(`is_reference_repoint_by_move`). Every other right side reached `evaluate_assignment`, which raised E0926 kind 1
before evaluating the right side, so its message described every right side as a value. No rule said what `=` stores
into a reference binding: the left side's type (R-ASSIGN, VERDICTS-117).

## The fix

R-ASSIGN, BORROW_CHECKER_COMPLETENESS P1b-1a (`evaluate_reference_assign`): the right side is evaluated first; a call
returning a reference and a `cond`/`match`/block whose every result is a reference re-point `r`. Of what still
reaches E0926 with a reference on the right, a reference-typed value that no re-point takes yet (P1b-1b,
`r = ident(&y)`) and a reference parameter on the left get their own message, whose help names the re-point
(`r = &place`, or a mutable local re-pointed in the parameter's place) and never `r.* = …`. A value on the right keeps
kind 1's text, which is right there.

## Tests

`tests/borrow-spelling.test.yo`: the two R-ASSIGN tests (a call, a `&mut` call, a loop; a `cond`, a block, a
`match`), `bs_repoint_generic_result`, `bs_repoint_param`, `bs_repoint_value_rhs`, `bs_repoint_mode_mismatch`,
`bs_repoint_root_written`. G-B: `tests/origins/unsound/p1b-repoint-*` (each negative with its two-statement twin;
`p1b-repoint-call-result-pos`, `-mut-pos` and `p1b-repoint-chain-pos` run under ASan).
