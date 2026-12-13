# A `<:` witness member call misses a generic impl whose binder is only a trait argument: `(D <: From(S)).from` emits an undeclared C identifier

**Severity:** S2 — a program that passes `yo check` emits C that does not compile, with no
diagnostic at the failing site. It blocks FX1-b (VERDICTS-103: the blanket
`impl(generic(E : Type), where(E <: (Error, Clone)), AnyError, From(E)(…))` in `std/error.yo`):
`try`'s conversion lowers to exactly this witness call, so every conversion the blanket impl
serves would emit the broken C.

- Filed: 2026-12-13 by lane `v89/fx1b`, from the FX1-b probe `p6b` re-run on the matcher fix.
- Reproduces on develop `cf636d473` (the matcher fix of
  `issues/fixed/2026-12-01-a-generic-impl-never-matches-when-the-receiver-does-not-bind-a-trait-argument.md`
  included): `yo check` passes, `yo compile` fails at the C compiler.
- Status: fixed 2026-12-13 by lane `v89/fx1b` (v0.2.89, in FX1-b's PR). The same build also
  showed the seed consequence: with the six per-enum `AnyError` impls deleted, a builder
  WITHOUT this fix (the v0.2.88 seed) cannot compile the tree — its own std conversion sites
  (`fs/file.yo` and the HTTP/TLS stack) emit the undeclared identifier — so FX1-b lands the
  blanket beside the six in v0.2.89 and the six are deleted only once the seed carries this
  fix (v0.2.90, on the v0.2.89 seed).
- No duplicate: the 2026-12-01 issue is the TRAIT-PREDICATE half (E0602/E0610 at the bound);
  this is the member-call half, which the fix left on the name-only scan path.

## Reproducer

`issues/repros/2026-12-13-a-witness-member-call-misses-a-generic-impl-whose-binder-is-only-a-trait-argument.yo`
— an error enum with `Display`, `Error()` and `derive(…, Clone)`, the blanket impl written in
the file, and a `try` that converts it into `AnyError` (the shape `std/error.yo` ships after
FX1-b). On develop:

```text
$ yo check repro.yo            # evaluator OK
$ yo compile repro.yo
repro.c:2625:138: error: use of undeclared identifier '__yo_t_271596633474944233'
yo: error: compile: C compiler failed (exit 1) on repro.c
```

The emitted call site reads
`((T (*)(S))__yo_t_271596633474944233.__yo_v_from)(value)` — a reference to a trait-impl
constant that was never declared.

## Root cause

`std/prelude.yo`'s `__yo_try_from` is `(fn(generic(S, D), value : S, where(D <: From(S))) -> D)((D <: From(S)).from(value))`:
the conversion is a `<:` WITNESS member call. The witness path of property-access evaluation
(`src/evaluator/exprs/property-access.yo`, the `TypeVal + TraitT` arm) resolves the member by
scanning generic impls by NAME through `find_methods_from_generic_impls`
(`src/evaluator/values/impl.yo`), which calls `try_match_generic_impl` with NO wanted trait.
The 2026-12-01 fix threads the asked-for trait into the match only through the
`g_tmgi_wanted_trait` side channel, set by `find_matching_generic_impl` (the trait predicate,
`type_implements_trait` step 8) — which is why `yo check` (the E0935 gate `_require_from` →
`type_implements_trait_bool`) accepts the blanket impl while the member scan still cannot
match it: the impl's binder `E` occurs only as the trait argument `From(E)`, the receiver
`AnyError` is concrete, and without the wanted trait no pass binds `E`. The scan finds no
candidate, the member falls to the trait's declared FIELD with an `UnknownVal`
(`create_unknown_val`), and codegen emits the documented fallback — a record-member call
through the witness's TYPE C name, an undeclared identifier (the same shape the arm's own
comment records from `issues/repros/iso-witness-member-call.yo`).

A receiver-bound generic impl (`impl(generic(E), Wrap(E), From(E)(…))`) matches the name-only
scan (the receiver binds `E`), which is why the control probe compiles: only the
trait-argument-bound shape is affected.

## Fix

`find_trait_methods_from_generic_impls(concrete_type, method_name, wanted_trait, env)`
(`src/evaluator/values/impl.yo`): the trait-aware twin of `find_methods_from_generic_impls`,
its cache name carrying the wanted trait's key beside the method name (the two scans can
disagree — the trait-aware one matches more impls — so they cannot share a name-only cache
entry). It runs the same `_find_methods_from_generic_impls_scan`, which now takes the wanted
trait and sets `g_tmgi_wanted_trait` before each `try_match_generic_impl` call, exactly as
`find_matching_generic_impl` does at the trait predicate. Entries of other traits are
unaffected: the recovery reads `wanted` only when the impl's own trait has the asked trait's
base key. The witness path in `src/evaluator/exprs/property-access.yo` calls the twin with
the full trait application it holds (`From(S)` with its `is_concrete` receiver).

Test: `tests/impl.test.yo`, "a witness member call binds the trait argument the receiver
does not name" — the blanket `From(E)` on a concrete receiver, resolved as a member value
(the regression compiles and runs; before the fix it emitted the undeclared identifier).
