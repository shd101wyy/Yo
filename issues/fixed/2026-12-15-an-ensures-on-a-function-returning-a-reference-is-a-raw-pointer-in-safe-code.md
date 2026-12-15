# An `ensures` on a function returning a reference is "raw pointer values are not available in safe code" on the hidden result

**Severity:** S2 — every projection function (`-> &T`, `-> &mut T`) with a run-time-checkable `ensures`, even `ensures(true)`, is rejected, and the diagnostic names a compiler-synthesized binding.

Found 2026-12-15 by lane `v90-s1-vpin` (Claude Opus 5.5). Reproduced on the stage 1 of develop `239c917dc` built by the
v0.2.88 seed, and on the v0.2.88 seed. Without the `ensures` the function checks clean.

## Reproducer

```yo
sel :: (fn(s : &i32, ensures(true)) -> &(i32, s))({
  s
});
export(sel);
```

`yo check`:

```text
error: Raw pointer values are not available in safe code: '__yo_contract_ret_0' has type '*(i32)'.

To borrow the elements of a collection, iterate it with 'for(&coll, x => ...)' (read-only) or 'for(&mut coll, x => ...)' (in place). If this file genuinely needs raw pointers, declare 'pragma(Pragma.AllowUnsafe);'.
  --> tmp/p/b2.yo:1:51
  |
1 | sel :: (fn(s : &i32, ensures(true)) -> &(i32, s))({
  |                                                   ^^^^^^^^^^^^^^^^^^^
```

`-> &mut(i32, buf)` with `ensures(buf.* == i32(5))` is the same error.

## Root cause (to confirm)

The contract wrapper binds the body's result to the hidden `__yo_contract_ret_0` before it asserts the `ensures`. A
projection body's value is lowered to `addr_of(...)`, so the binding is typed `*(i32)`, a raw pointer, which safe code
may not hold. The sibling for a result that holds a `&mut` is E0912 on the same binding
(`issues/fixed/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912-on-the-hidden-result.md`); both want the
binding typed as the declared result (its reference type and origin). A clause that cannot run (one calling a `logic`
function) splices no assert and is not affected.

## Test

A cli case with the reproducer: `yo check` rc 0, and `yo compile` + run exits 0.

## Fix

Fixed in v0.2.90 by `v0290/ref-ensures` together with its twin,
`issues/fixed/2026-12-15-a-reference-result-with-an-ensures-rejects-an-indexed-place-as-its-value.md`: the hidden exit
binding is bound as the declared result, `&T` or `&mut T` with its origin (`_bind_contract_exit_reference`,
`src/evaluator/exprs/initialization-assignment.yo`), so a projection under a run-time `ensures` holds no raw pointer.
Tests: `tests/contracts-every-return.test.yo` ("ensures(true) on a function returning a reference parameter", the
`sel_bare` and `pass_dyn` cases) and the cli case `contracts-runtime-reference-result`.
