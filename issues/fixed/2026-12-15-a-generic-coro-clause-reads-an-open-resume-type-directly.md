# A generic `coro` clause reads an argument of open type `T` directly

**Severity:** S1. Q2's rule says `yields` and `completes` read a non-`Copy` argument `a` only inside `old(...)`, because the body owns the argument after the resume enters. A generic producer, `Coroutine(T)`, read `a` directly in its clause and compiled: at `T = String` the clause reads an argument the body may already have dropped. The same function at a concrete `String` is E0948, as designed.

Found by the second reader of `v0289/coro3` and confirmed by the coordinator on the union stage 1 (2026-12-15).

## Reproducer

`issues/repros/2026-12-15-a-generic-coro-clause-reads-an-open-resume-type.yo`: `same(generic(T : Type), _k : &T, where(T <: Eq(T)), ensures(completes(c, (a, r) => (a == a))))`, whose body drops the second resume's argument (`drop(x)`), driven with `String`. With the stage 1 of `b397455c9` it compiles (one `-Wuninitialized-const-pointer` warning) and prints `done`, exit 0. At `String` in place of `T` it is E0948.

## Root cause

`_step_clause_form` (`src/evaluator/builtins/gen.yo`) asked `type_requires_explicit_copy(&resume)`. For an open type variable that is false, and the splice runs once, where the function is defined, for every `T` a call may bring.

## Fix

`_value_is_copy`: an open type parameter (`SomeT` with no resolution) is `Copy` only when it implements `Copy` under the function's bounds (`T <: Copy`); any other type keeps `type_requires_explicit_copy`. The same judgment decides whether an `old(...)` snapshot of the argument is `Copy` (`issues/fixed/2026-12-15-a-coro-clauses-non-copy-old-snapshot-is-dropped-uninitialized-at-a-resume.md`).

## Tests

`tests/coroutines.test.yo`:
- "a generic coroutine reads an open argument type only inside old(...) (CV-1a, E0948)": compiles before, E0948 after.
- "a generic coroutine under T <: Copy reads its argument directly (CV-1a)": runs, before and after.
