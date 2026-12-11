# The verifier encodes a `T.from_int_literal(n)` divisor at the wrong bit width

**Severity:** S2 — a refinement predicate `x % T.from_int_literal(2)` makes the function that uses it a `solver-error` instead of proving it, so `T(<literal>)` cannot be migrated to `T.from_int_literal(...)` (GCM-3's spelling) in a verified predicate

**Found:** 2026-12-11, migrating `tests/spec/fixtures/*/spec-alias-*.yo` off `T(<literal>)` for GCM-3.

## Reproducer

`tmp/fixme3.yo`:

```yo
pragma(Pragma.Verify);
EvenI32 :: (fn(comptime(T) : Type, where(T <: Integer)) -> comptime(Type))(refine(T, logic((fn(x : &T) -> bool)((x.* % T.from_int_literal(2)) == T.from_int_literal(0)))));
Ev :: EvenI32(i32);
half :: (fn(v : &Ev) -> i32)(v.* / i32(2));
export(half);
```

`yo verify ./tmp/fixme3.yo --std-path ./std` (stage 1 of 2f2a11692, z3 5.1.0):

```text
  solver-error  fn@tmp/fixme3.yo:3 [verify]
    fn@tmp/fixme3.yo:3/divisor-nonzero@2:118: SOLVER-ERROR  z3 rejected the script: (error "line 9 column 40: Sorts (_ BitVec 32) and (_ BitVec 1) are incompatible")
```

With `T(2)` and `T(0)` in place of the `from_int_literal` calls, the same function proves. The obligation is
the AoRTE divisor check of `%` (column 118). Its divisor, the folded `T.from_int_literal(2)`, is encoded as a
1-bit vector, while the dividend `x` is 32-bit.

## Root cause

Not pinned. The fold of a static trait call with compile-time arguments
(`issues/fixed/2026-12-04-the-verifier-does-not-fold-a-static-trait-call-with-compile-time-arguments.md`)
gives the folded constant a sort that does not follow the instantiated `Self`. The divisor obligation then
compares it with a zero of the dividend's width.

## Status

Open. A fix needs a `tests/spec` case with the reproducer above that proves.
