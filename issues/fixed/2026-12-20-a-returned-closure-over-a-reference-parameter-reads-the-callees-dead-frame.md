# A returned closure over a `&T` parameter reads the callee's dead frame (stack-use-after-return)

**Severity:** S1 — memory unsafety in generated code: a program the checker accepts reads a dead stack
frame. AddressSanitizer reports `stack-use-after-return`; without it the closure reads whatever the
callee's frame later holds.

- Filed: 2026-12-20, by the `v91-closures` lane (P4-1), on `v0291/closures-p41`.
- Component: `src/types/utils.yo` (`_result_may_point_into_params`, read by `fn_param_is_ptr_borrow`).
- Reach: only with P4-1 (`v0291/closures-p41`, hunk H5), which accepts returning a closure whose capture
  record copies a reference parameter. develop does not reproduce it: develop (`a29c73d542`-equivalent
  stage 1) rejects the reproducer with
  `error[E0909]: This value borrows \`p\` (the capture \`p : &p\` at tmp/s1/rcap.yo:5:53), so it is second-class and cannot be returned: a borrow never outlives the scope that lends it.`
- Status: FIXED (`926ac092cb` on `v0291/closures-p41`): the stage 1 built from `b1df8829f5` (`yo-p41e`) runs the
  reproducer and the named-function variants clean under ASan at `--optimize 0` and `1`, and
  `tests/closure-capture-list.test.yo` passes 70/70.

## Reproducer

`issues/repros/2026-12-20-a-returned-closure-over-a-reference-parameter-reads-the-callees-dead-frame.yo`:

```yo
{ String } :: import("std/string");
_ClNamed :: struct(s : String);
main :: (fn() -> unit)({
  mut(n) := _ClNamed(s : String.from("abc"));
  f := (fn(p : &_ClNamed) -> Impl(Fn() -> usize))({ p }() => p.s.len())(&n);
  _ := f();
});
export(main);
```

`yo compile <repro> --std-path ./std --optimize 0 --sanitize address --cc clang -o rcap && ASAN_OPTIONS=detect_stack_use_after_return=1 ./rcap`
on the P4-1 stage 1 `yo-p41c` (built from `a0568a5959`), verbatim (addresses vary):

```text
==1176655==ERROR: AddressSanitizer: stack-use-after-return on address 0x7bffb35ff2a0 at pc 0x5555556ccf7e bp 0x7bfff3ffec30 sp 0x7bfff3ffec28
READ of size 24 at 0x7bffb35ff2a0 thread T1
    #0 0x5555556ccf7d  (/tmp/s1-rcap-p41c+0x178f7d)

Address 0x7bffb35ff2a0 is located in stack of thread T1 at offset 32 in frame
    #0 0x5555556ccd7f  (/tmp/s1-rcap-p41c+0x178d7f)

  This frame has 1 object(s):
    [32, 56) '__yo_v_p.byval' <== Memory access at offset 32 is inside this variable
SUMMARY: AddressSanitizer: stack-use-after-return (/tmp/s1-rcap-p41c+0x178f7d)
```

The same happens with named functions (`mk :: (fn(p : &_ClNamed) -> Impl(Fn() -> usize))({ p }() => p.s.len());`,
and the renamed entry `{ q : p }`), and on `tests/closure-capture-list.test.yo`'s row "a `&T` parameter's copy
borrows the parameter (R-CAP-2)" (`Test failed with exit code 256`). At `--optimize 1` the callee is inlined into
`main`, the frame stays live and ASan stays quiet; the read is still out of a dead C scope.

## Root cause

Decision 34's ABI passes a `&T` parameter BY VALUE unless it may outlive the call (`fn_param_is_ptr_borrow`):
the result may point into it (`_result_may_point_into_params`), a parameter may store it, or the slot spells
`static`. `_result_may_point_into_params` answered `true` for a borrow result, a type that carries an origin, and
an opaque value result (`Impl(Iterator(...))`), but not for an `Impl(Fn(...))` result, whose capture borrows live
in the side table, not in the type. So `mk`'s parameter is lowered as a struct copy `__yo_v_p`, and the capture
`{ p }` (a copy of the reference) is emitted as its address:

```text
static inline __yo_t_8870478557161074399 yo_id_...(__yo_t_9781230825866968128 __yo_v_p) {
  __yo_t_8870478557161074399 ... = (__yo_t_8870478557161074399){ .__yo_v_p = (&(__yo_v_p)) };
```

Once `mk` returns, the closure's capture points into its dead frame. Before P4-1 no closure that copies a
reference parameter could be returned (E0909), so the ABI never needed the case.

## Fix

`_result_may_point_into_params` is also `true` for any `Impl(...)` result that is not a future, read off the
signature (resolved or not), so the definition and every call site agree: the parameter is pointer-passed and
the capture record holds the caller's pointer. A `&Impl(Fn(...))` parameter of such a function is specialized per
closure, and the specialization's re-bind dropped the pointer flag
(`issues/fixed/2026-12-20-a-specialized-closure-parameter-passed-by-pointer-is-read-as-its-value.md`, an S1 of its own on
develop, fixed first on `fix/closure-param-loan-result` and merged here): without it `_cl_ret_imm`'s `f.*` did not
compile once its parameter became pointer-passed. Test: `tests/closure-capture-list.test.yo`, "a closure returned
over a `&T` parameter reads the caller's place" (fails under ASan on `yo-p41c`, `stack-use-after-return` on
`__yo_v_p.byval`), and the R-CAP-2 row.
