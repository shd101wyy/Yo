# The verifier does not fold a static trait call whose arguments are all compile-time

**Severity:** S3 — a spec that reads a literal through a trait (`T.from_int_literal(0)`) makes its callers' proofs `n/a` instead of `ok`; nothing is wrong at run time, and a trait constant or `T(0)` still proves

**Status:** FIXED (GENERIC_CONTRACT_MODEL GCM-1a)
**Found:** 2026-12-04, GENERIC_CONTRACT_MODEL audit (`plans/backlog/GENERIC_CONTRACT_MODEL.md`, measurement M10).
**Measured:** published seed `yo 0.2.83`, `yo verify tmp/gcm/fixme.yo --std-path ./std`.

## Symptom

`FromIntLiteral` is the prelude trait GCM-0b adds so that a bounded generic can write a literal. `std/spec`'s families would move from `T(0)` to `T.from_int_literal(0)`; the verifier cannot read the result.

```yo
FromIntLiteral :: trait(
  from_int_literal : (fn(comptime(value) : comptime_int) -> Self)
);
impl(i32, FromIntLiteral(from_int_literal : (fn(comptime(value) : comptime_int) -> Self)(i32(value))));
Pos :: (fn(comptime(T) : Type, where(T <: (Ord(T), FromIntLiteral))) -> comptime(Type))(
  refine(T, logic((fn(x : &T) -> bool)(x.* > T.from_int_literal(0))))
);
recip :: (fn(x : Pos(i32)) -> i32)(i32(1) / x);
```

`yo verify` prints:

```text
verify: target: tmp/gcm/fixme.yo (1 .yo file(s), mode verify)
  n/a      fn@tmp/gcm/fixme.yo:7 [verify] — no contracts; body outside the verifiable subset: call to a callee without contracts (not spec-transparent: its body is outside the verifier subset (unbound runtime name '0'))
verify: 0 ok, 0 assumed, 1 outside-subset, 0 unproven, 0 infeasible, 0 contradictory, 0 refuted, 0 solver-error, 0 subset-error (0 of the ok vacuous) — 0 queries, 0 cached, 0 folded, 0 probe queries (0 cached), 0 ms
```

The same file with `where(T <: Integer)` and `T(0)` in place of the trait call reports `ok  fn@tmp/gcm/fixme-t0.yo:7 [verify] — 1 obligation(s) proved`. A trait constant (`T.ZERO`) proves too.

## Root cause

The verifier inlines a callee's body when it is spec-transparent. The body of `from_int_literal` for `i32` is `i32(value)`, where `value` is a `comptime(value) : comptime_int` parameter, and the call's argument is the literal `0`. The inlined body reaches the atom `0` with no folded compile-time value recorded for it, so the term builder takes its runtime path, looks `0` up among the bound names and fails with `unbound runtime name '0'` (the `_fail_subset` in the atom case of `src/verifier/vc.yo`, near line 2226). A static trait call whose arguments are all compile-time values should be evaluated to the constant it denotes before the body is walked, the way a literal conversion already is.

## Fix and test

The fix folds a static trait call whose arguments are all compile-time values to the constant it evaluates to, in the verifier's call walk. It blocks `std/spec`'s move to `from_int_literal` (GCM-1 lists it). A test that fails before the fix and passes after it goes in `tests/spec/`: the file above, expecting `ok` for `recip`. It is added with the fix.

## Resolution

The call does not need a constant fold. A `comptime` parameter makes every call
reach the specialization at its value: `T.from_int_literal(0)` at `T = i32` calls
the specialization of `from_int_literal` at `value = 0`, whose body `i32(value)`
already carries the folded value `0`. The walk failed because
`_logic_fn_app_term` (`src/verifier/vc.yo`) passed the comptime actual `0` as an
argument of the uninterpreted definition: `comptime_int` has no SMT sort, so the
atom fell through to the runtime-name lookup.

A comptime parameter is now not an argument of the definition: the walk drops it
and its actual, and the specialization's body defines the function. The
parameter counts as comptime when its flag says so, or when the actual has a
compile-time-only type (`comptime_int`, `comptime_float`). The flag is read under
the specialization's id, else under its base's id; the flags are keyed by the
generic definition. A definition left with no runtime parameter is a constant,
and its axiom is the equation `f == body` (SMT-LIB has no `forall` over an empty
variable list). Each value is its own specialization, so `from_int_literal(0)`
and `from_int_literal(5)` are two constants.

Tests, both asserted by `tests/internal/verifier-refine.test.yo`:

- `tests/spec/fixtures/valid/refine-from-int-literal.yo`: `recip` and `caller`
  are both `ok`.
- `tests/spec/fixtures/negative/refine-from-int-literal-two-values.yo`:
  `x > 0` does not give `x > 5`, so `from_pos` refutes.
