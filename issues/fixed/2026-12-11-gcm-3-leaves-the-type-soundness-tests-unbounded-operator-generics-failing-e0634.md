# GCM-3 leaves the type-soundness tests' unbounded operator generics failing (E0634)

**Severity:** S3. A test file that was green stopped compiling on develop: every one of the 75 tests in `tests/type-soundness.test.yo` failed. No compiler behaviour is wrong.

Found 2026-12-11 by the v0.2.87 lane `refcollapse`, on develop `7b89c9df9` (GCM-3, #2410).

## Reproducer

```sh
yo test tests/type-soundness.test.yo --std-path ./std --parallel 1
```

```text
error[E0634]: no bound of `T` provides `+` (`T` declares no bound)
    |
198 | _p6_twice :: (fn(generic(T : Type), x : &(T)) -> T)((x.(*)) + (x.(*)));
help: add `T <: Add(T)(Output := T)` to the `where(...)` of the signature that declares `T`, or list `T` in its `duck(...)` clause to check this use at each instantiation instead
```

## Root cause

GCM-3 makes a use that no bound provides an error at the definition (E0634). `_p6_twice` adds a `T` that declares no
bound, and its three forwarders pass their own unbounded `U` to it. The test needs the per-instantiation check: it
expects `_p6_twice(())` to fail with the operator error. A bound would turn that error into an unsatisfied bound.

## Resolution

The four functions list their binder in `duck(…)`, and the file passes 75/75. The test is the file itself.
