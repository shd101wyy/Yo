# A projection lent into a `static`-typed local skips the annotation's origin check

**Severity:** S3 — the annotation is a false statement the compiler accepts, but no use of the local can act on
it: the binding is a second-class local borrow of the owner, so the owner stays frozen while it lives, a return
of it is E0912 and every store of it into a `static` holder is E0923 at that store. Nothing reads freed memory.

- Filed: 2026-11-30 by the `v83-pre` lane (S3b-`str` PR E), while writing VERDICTS-74 test 4
  ("`&s.*` into a `&(str, static)` slot is E0923").
- Reproduces with a tree binary built from `v0282/s3b-str-pr-b` at `08ccf5092` plus PR E's std
  (`impl(String, Deref(Target : str))`), and for `ArrayList`'s `Deref` with no PR E at all.
- **Status:** fixed on `v0283/s3b-str-pr-e`.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  (r : &([i32], static)) = &xs.*;
  println(r.len());
});
export(main);
```

`yo check` accepts it. The same annotation over a plain lend is rejected:

```text
error[E0923]: Cannot keep this value in `r`: its type is declared over the empty origin `static` (`&i32`), which holds only values that borrow no place, and the value holds `x` (decision 49; plans/backlog/REFERENCES_AND_ORIGINS.md O3).
```

(for `x := i32(1); (r : &(i32, static)) = &x;`). With PR E, `(l : &(str, static)) = &s.*` and
`(l : &(str, static)) = &s(usize(0) .. usize(2))` over a local `String` were accepted the same way.

## Root cause

`_evaluate_inout_local_binding` (`src/evaluator/exprs/initialization-assignment.yo`) reads the annotation's
origin (`(y : &(T, o)) = &place`, BORROW_CHECKER_COMPLETENESS §7 P3) and checks it against the lent place's
root, but only on its own path. An owner's `&w.*` (rewritten to `w.deref()`) and a range view `&w(a .. b)`
leave that function early through `_bind_projection_result`, which never saw the annotation: the binding got
the projection's elided origin and the annotation was dropped.

## Fix

The annotation's origin names are read once, before either path, and both paths run one check,
`_annotation_declared_origin`: for the empty origin the value must be static (`_static_value_offense`, so a range
of a `&(str, static)` binding stays static, VERDICTS-74 rule 3), and a named origin must hold each root. The
projection binding also records the declared origin as its bound type, as the place lend does.

Tests: `tests/string/string-as-str.test.yo` (`_sas_deref_typed_static_local`, `_sas_range_typed_static_local`),
`tests/origins/unsound/static-string-deref-typed-local.yo` and `static-string-range-typed-local.yo`; the positive
control `static-str-range-of-static-pos.yo` (a range of a local holding a literal into a `&(str, static)` local)
stays accepted.
