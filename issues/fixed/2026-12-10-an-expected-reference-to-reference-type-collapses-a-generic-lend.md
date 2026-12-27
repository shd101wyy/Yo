# An expected `&&T` type collapses a generic call's lend of a reference binding (E0601)

**Status: FIXED** — does not reproduce in the code of v0.2.95 (re-checked 2026-12-27); fixed in v0.2.94 or earlier. Test: `tests/s2-triage.test.yo`.

**Severity:** S2. A correct program is rejected. A generic call that lends a reference binding (`rid(&r)` with
`r : &i32`, P3: `&r` is a `&&i32`) checks when its result is bound bare, and fails when the result meets an expected
`&&i32`: a typed binding, or a constructor field such as `Option(&(&i32)).Some(rid(&r))`.

Found 2026-12-10 by the v0.2.87 lane `refcollapse`
(`issues/fixed/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md`). It reproduces
on a develop build at 11fb9c773.

## Reproducer

`issues/repros/2026-12-10-an-expected-reference-to-reference-type-collapses-a-generic-lend.yo`:

```yo
{ assert } :: import("std/assert");
rid :: (fn(generic(U : Type), a : &U) -> &U)(a);
k :: (fn(r : &i32) -> bool)({
  (t : & &i32) = rid(&r);
  t.*.* == i32(1)
});
main :: (fn() -> unit)({
  i := i32(1);
  assert(k(&i), "t refers to r");
});
export(main);
```

```text
error[E0601]: Incompatible types:
- Expected: &&i32
- Given   : &i32
  --> issues/repros/2026-12-10-an-expected-reference-to-reference-type-collapses-a-generic-lend.yo:4:4
```

What checks:

- `t := rid(&r); (t.*.* == i32(1))`: the bare binding infers `U := &i32` and `t : &&i32`.
- `t := rid(&r); o := Option(&(&i32)).Some(t)`.
- `(t : &(&i32)) = rid(rr)` with a parameter `rr : &(&i32)`.

What fails the same way: `Option(&(&i32)).Some(rid(&r))`, with "Incompatible types for field `value`".

## Root cause (not located)

The likely route, not yet confirmed by a trace: the expected type reaches the call before its argument is typed.
The binder for `U` is then solved from the result (`&U` against `&&i32`, so `U := &i32`), and the argument `&r` is read at the slot `&U` without the P3 self-lend
note. It types as the collapsed `&i32`, so the result is `&i32`. The bare form types `&r` first, as a lend of `r`'s
own storage. The next step is a trace of `note_self_lend_operand` and `is_reference_self_place` for the `&r` operand
on both forms.

## Test

The fix adds the reproducer and the `Option(&(&i32)).Some(rid(&r))` form as rows of
`tests/borrow-spelling.test.yo`, next to "&h.r lends a reference field itself, a `&&T`".
