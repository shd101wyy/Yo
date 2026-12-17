# An element read through a shared reference value's `.*` passes a `const T*` to the index method

**Severity:** S2 — a valid program that `yo check` accepts fails in the C compiler: `c.*(i)` on a value
`c : &ArrayList(i32)` (`c := pp.*` on `pp : & &ArrayList(i32)`) emits the index call with a `const` receiver, which
clang rejects.

- Filed: 2026-12-16 by lane `v91-s2-origins` (Claude Opus 5.5), while fixing
  `issues/fixed/2026-12-15-an-element-read-on-a-reference-value-is-e0606.md`: that doc's "the explicit `c.*(i)`
  compiles" holds for `yo check` only. Reproduces on the stage 1 of `integ/v0290` `06323fc7f`.
- Status: fixed (below).

## Reproducer

[`repros/2026-12-16-an-element-read-through-a-shared-reference-values-star-passes-a-const-pointer.yo`](../repros/2026-12-16-an-element-read-through-a-shared-reference-values-star-passes-a-const-pointer.yo):

```yo
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(7));
  p := &xs;
  pp := &p;
  c := pp.*;
  assert(c.*(usize(0)) == i32(7), "the explicit c.*(i)");
});
export(main);
```

`yo compile r.yo` (stage 1 of `06323fc7f`, inside `nix develop`, clang):

```text
r.c:2330:158: error: passing 'const __yo_t_1696530589109679764 *' (aka 'const struct __yo_t_1696530589109679764_struct *') to parameter of type '__yo_t_1696530589109679764 *' (aka 'struct __yo_t_1696530589109679764_struct *') discards qualifiers [-Werror,-Wincompatible-pointer-types-discards-qualifiers]
yo: error: compile: C compiler failed (exit 1) on r.c
```

## Root cause

A shared reference VALUE's C is `const T*` (`__yo_t_… const * __yo_v_c = (*__yo_v_pp);`). The Index dispatch's
codegen (`_generate_index_trait_call`, `src/codegen/exprs/generation.yo`) lends the indexed place as `&callee`, so
`c.*(i)` becomes `index(&(*__yo_v_c), i)`: a `const T*` where the method's `self : &Self` lowers to a `T*`. A method
call on the same value reads its receiver through a `T*` (`_reference_value_at_own_slot`,
`src/codegen/exprs/other-fn-call.yo`, `(*((T*)__yo_v_c))`), so `c.len()` compiled; the subscript path had no such
step. `&c.*(i)` (the address-of lowering in `src/codegen/exprs/ptr-fns.yo`) had the same gap.

## Fix

Fixed 2026-12-16 on `v0291/s2-origins`. `shared_reference_deref_pointee` (`src/codegen/exprs/dispatch.yo`) recognises
a callee that is the `.*` of an object typed `&T` (shared, sized `T`), and both index emitters lend its place as
`((T*)&(*c))`, the pointer every `&Self` slot lowers to, as the method-call path does. A `&mut T` value is a `T*`
already and is not cast; an unsized receiver keeps its fat pair.

Test: `tests/ref-of-ref.test.yo`, "an element read on a reference value reads through it", whose first assert is the
explicit `c.*(usize(0))`. On the base stage 1 the file does not compile (it stops earlier, at the E0606 of the
implicit form); with this lane's stage 1 it compiles and runs.
