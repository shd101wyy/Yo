# A labeled reference result `-> (name : &T)` is rejected as a borrow on the label

**Severity:** S3 — a projection whose result is named, `-> (r : &T)` or `-> (r : &mut T)` with an elided origin, does
not compile, and the diagnostic recommends the spelling that was written. The workaround spells the origin,
`-> (r : &(T, p))`. The name is what an `ensures` reads the result by.

Found 2026-12-15 by lane `v90-ref-ensures` (Claude Opus 5.5) while writing the tests for
`issues/fixed/2026-12-15-a-reference-result-with-an-ensures-rejects-an-indexed-place-as-its-value.md`. The v0.2.88 seed
and develop `6619f383e` agree.

## Reproducer

```yo
sel :: (fn(s : &i32) -> (out : &i32))({
  s
});
export(sel);
```

`yo check`:

```text
error: A borrow result is written on the type, not the label: `-> (name : &T)` or `-> (name : &mut T)`.
  --> d2.yo:1:32
  |
1 | sel :: (fn(s : &i32) -> (out : &i32))({
  |                                ^^^^^^^^
```

`tests/ref-return-ban.test.yo`'s `labeled_ref_return` expected an error for a labeled `&mut` result whose body yields a
value; it passed on this error instead, which is about the spelling.

## Root cause

Decision 42's parse-time rewrite (`_borrow_spelling_rewrite` in src/expr.yo) handled a labeled result slot with
`_bs_param`, the parameter rewrite, which puts the mode on the label: `__yo_imm(out) : i32`. The evaluator
(`evaluate_function_type`, src/evaluator/types/function.yo) reads a result's mode on its type, as the unlabeled
`-> &T` is rewritten (`out : __yo_imm(i32)`), and rejects a mode on the label. A spelled origin `&(T, p)` is no sigil
for the rewrite, so that form was left alone and worked.

## Fix

The result slot has its own rewrite, `_bs_result_param` (src/expr.yo): `name : &T` becomes `name : __yo_imm(T)` and
`name : &mut T` becomes `name : __yo_mut(T)`, the form the evaluator reads.

Tests: `tests/ref-return-ban.test.yo` ("a labeled reference result is a projection": a `&mut` and a `&` labeled
projection, written and read through; `labeled_ref_return` now names the error it expects, "a projection");
`tests/contracts-every-return.test.yo`'s `pick` reads its labeled `-> (r : &i32)` in an `ensures`.
