# Binding a shape form's reference result with `:=` is E0901

**Severity:** S3. A correct program is rejected, but the form has a spelling that compiles: a fold with a
`&mut H` accumulator written `_ := Type.fold_fields(self, hasher, hash_field);` is E0901 over an enum or a struct
without fields. The statement `Type.fold_fields(self, hasher, hash_field);` compiles and runs.

Found 2026-12-13 by the v0.2.89 lane `rf1b` (`armref`), while fixing
`issues/fixed/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.md`, whose reproducer binds the fold
with `_ :=`.

## Reproducer

`issues/repros/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.yo` (unchanged) on `armref`:

```text
error[E0901]: use of moved value: cannot copy `(Type.fold_fields)(self, hasher, hash_field)`, whose type `&mut SipHasher13` is move-only, and it cannot be moved either: it is a `&mut` borrow, which names storage the caller owns. Lend it on with `&mut`, or move the caller's value.
   --> issues/repros/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.yo:13:16
```

The same program with each `_ := Type.fold_fields(...)` written as a statement runs.

## Root cause

The fold's lowering yields the accumulator reference from each `match` arm, or as `init` itself over a struct
without fields (R-TAIL leaves of the lowering, `evaluate_shape_form` in `src/evaluator/builtins/derive.yo`). The
`:=` sees the form call, not its lowering. `ref_chain_leaves_of` gives `.None` for a call of `Type.fold_fields`,
and `projection_call_mode_of` gives `.None` for a builtin form. So the binding is a plain value binding of a
reference-typed value, and moving it out of the lowering's leaf (a `&mut` parameter there) is E0901. A struct with
fields is accepted, because its lowering is a chain of helper calls and the `:=` binds the outer call's result.

## Fix direction

At a `:=` whose initializer is a shape form, the lowering's chain leaves are the binding's leaves: the binding
binds the reference and takes the union of the leaves' origins, as `_bind_projection_result` does for a written
chain.

## Test

To add with the fix: the reproducer as a run test in `tests/shape-forms.test.yo`, with `_ :=` and with a named
binding (`acc := Type.fold_fields(self, hasher, hash_field); acc.write_u64(...)`).
