# A slice reference returned by a generic call rejects its methods: `z.len()` is E0601

**Severity:** S2 — a valid program is rejected: a `&[T]` that comes out of a generic function or method at `T := &[i32]` (`id(&v.*)`, `Option(&[i32]).unwrap_or(...)`) cannot call `[T]`'s methods; the workaround is `z.*.len()` or `__yo_slice_len(z)`.

- Filed: 2026-12-11 (found while writing the tests of `issues/fixed/2026-12-11-a-slice-reborrow-inside-a-tuple-literal-emits-a-dereference-of-the-fat-pointer.md`).
- Status: open.

## Reproducer

`issues/repros/2026-12-11-a-slice-reference-returned-by-a-generic-call-rejects-its-methods.yo`:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
id :: (fn(generic(T : Type), x : T) -> T)(x);
main :: (fn() -> unit)({
  mut(v) := ArrayList(i32).new();
  v.push(i32(1));
  z := id(&v.*);
  n := z.len();
  println(&n);
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types: "Slice(i32)" and "&Slice(i32)"
  --> issues/repros/2026-12-11-a-slice-reference-returned-by-a-generic-call-rejects-its-methods.yo:9:8
  |
9 |   n := z.len();
  |        ^
```

Measured with the v0.2.86 seed on develop `db07e2db7`:

| Receiver | Result |
| --- | --- |
| `z := id(&v.*); z.len()` | E0601 |
| `(z : &[i32]) = id(&v.*); z.len()` | E0601 (an annotation does not help) |
| `id(&v.*).len()` | E0601 |
| `w := &v.*; z := id(w); z.len()` | E0601 (`w.len()` passes) |
| `z := f(&v.*).unwrap_or(&v.*); z.len()` with `f -> Option(&[i32])` | E0601 |
| `z := g(&v.*); z.len()` with a non-generic `g -> &[i32]` | passes |
| `z := id(&v.*); __yo_slice_len(z)` or `z.*.len()` | passes |
| `z := id("ab"); z.len()` (`T := &str`) | passes |
| `(fn(x : & &[i32]) -> usize)(x.*.len())`, also `y := x.*; y.len()` (v0.2.92 develop `26f8220839`, 2026-12-23) | E0601; `x.*.*.len()` passes, and so does the same over `& &str` |

## Root cause

Not yet located to a line. The mismatch is one reference level: `[T].len` takes `self : &Self`, and the receiver reaches the synthesizer (`src/evaluator/types/synthesizer.yo`, the `exp_tag != giv_tag` arm) as `&&[i32]`, so the method-receiver adjustment lends `z` once more as if it were not a reference. The value's type is the generic result `T` substituted at `&[i32]`; a non-generic `-> &[i32]` result and a `&str` result are recognised as references. The next step is to compare the type node of `id(&v.*)` with `g(&v.*)`'s at the receiver adjustment (a wrapper `t_refine_inner` would strip, or a substituted type variable).

## Fix and test

Make the receiver adjustment see a substituted `&[T]` as the reference it is. Test in `tests/unsized-places.test.yo`: every row of the table passes `yo test`.
