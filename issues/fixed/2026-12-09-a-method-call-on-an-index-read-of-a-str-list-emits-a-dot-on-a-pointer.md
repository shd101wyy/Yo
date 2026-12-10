# A method call on an index read of a list of `str` references emits `.` on a pointer

**Severity:** S2. The program fails to compile in the C compiler: `xs(i).len()` on an `ArrayList(&(str, static))`.

Found 2026-12-09 by lane v86-p1fix. It happened while rewriting a `str.test.yo` site from `xs.get(i)` to `xs(i)`, the workaround for `issues/fixed/2026-12-08-a-lending-getter-over-a-list-of-references-collapses-its-result-type.md`. Status: fixed 2026-12-10 by the v0.2.87 lane `refcollapse`.

## Reproducer

`issues/repros/2026-12-09-a-method-on-an-index-read-of-a-str-list.yo`:

```yo
{ ArrayList } :: import("std/collections/array-list");
{ assert } :: import("std/assert");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(&(str, static)).new();
  xs.push("cde");
  assert(xs(usize(0)).len() == usize(3), "a method on an index read");
});
export(main);
```

```text
error: member reference type '__yo_str *' is a pointer; did you mean to use '->'?
  ... ((yo_id_…_ret__str(&__yo_v_xs, 1ULL).len)) == (3ULL)
```

## What works

Binding the read first compiles and runs: `s := xs(usize(0)); s.len()`.

## Root cause

The C of a place read through a thin pointer was `(*p)` everywhere. That spelling is also the convention for an
UNSIZED place behind a fat pointer `F` (decision 49), and every lend or receiver site folds `(*F)` back to `F` (`unsized_lend_pair_code`,
`unsized_place_fat_code`). An element of type `&str` is a sized place that holds a fat pair, so the index read
`(*index(&xs, i))` was folded back to the thin pointer at a `&str` receiver or argument. Then `.len` landed on a
`__yo_str *`, and `xs(i) == "cde"` passed the pointer as the pair. A binding (`s := xs(i)`) reads the place without
the fold, so it worked.

Two codegen sites made the same mistake:

- `_generate_index_trait_call` (`src/codegen/exprs/generation.yo`) dereferenced the element pointer with `(*p)`.
- The projection-call paths in `src/codegen/exprs/other-fn-call.yo` also read the result as unsized. `_projection_result_unsized`
  classed a projection whose place type is `&str` as an unsized result, by peeling the reference.

## Fix

`thin_deref_code` (`src/codegen/utils/index.yo`) spells a read through a thin pointer of a place whose type is a fat
reference as `((*p))`. No fold matches that spelling. The index read and the five projection-call sites use it, and
`_projection_result_unsized` asks only whether the place type itself is unsized.

## Test

The fix adds the reproducer's assertion to `tests/str.test.yo`. The raw-pointer case reads `xs(usize(1)).len()` directly, and `tests/collections/getters-lend.test.yo` covers
the lending getter's `&&str` match payload.
