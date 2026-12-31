# Unbounded compile-time function recursion hangs `yo check`

**Severity:** S2: `yo check` and `yo compile` never finish and print nothing on a program that has no finite
evaluation; no wrong code is emitted, but the user gets no diagnostic and the process has to be killed.

**Status:** fixed in v0.2.96, as decided below, with one change: `_check_comptime_call_depth`
(`src/evaluator/calls/comptime-fn.yo`) counts the calls in progress per function and raises E1106 at 64 when an argument
is a type and at 1024 otherwise. A value recursion costs the same at every level, and `sum(n - 1)` from 5000 was
evaluated before, so 128 would have refused programs that work; a type holds all the types before it, and 128 levels
of `Nest(Option(T))` took 340 seconds, 64 take 13 (`issues/2026-12-28-a-type-nested-a-hundred-levels-deep-takes-minutes-to-check.md`). The notes print the
first call, the current one and, for a mutual recursion, the functions between. Tests:
`tests/generic-instantiation-compat.test.yo`, "a compile-time recursion that does not end is an error".

Filed 2026-12-02 by lane v83-cg3r while landing the E1106 specialization-depth limit
(`issues/fixed/2026-12-01-how-the-checker-stops-a-polymorphically-recursive-generic-function.md`), which bounds
nested *specializations* of a generic function but not nested compile-time *calls*. Fable's ruling
(`cg3` ruling 3) names this sibling and fixes its repair: reuse E1106 on compile-time call depth.

## Reproducers

A compile-time function that calls itself at a growing value:

```yo ignore
f :: (fn(comptime(n) : usize) -> comptime(usize))(f(n + usize(1)));
x :: f(usize(0));
```

A recursive type function at a growing argument (the probe the ruling asked for) behaves the same:

```yo ignore
Nest :: (fn(comptime(T) : Type) -> comptime(Type))(Nest(Option(T)));
X :: Nest(i32);
```

On develop `99011e747` + the lane's stage 1 (`yo-fix1`), with this commit's std:

```text
$ timeout 120 yo check p2.yo --std-path ./std; echo rc=$?
rc=124
$ timeout 120 yo check p3.yo --std-path ./std; echo rc=$?
rc=124
```

Neither prints a diagnostic before the timeout. (The ruling's own probe was killed at 60 s.)

## Root cause

A call to a function with `comptime(...)` parameters or a compile-time result evaluates its body during
checking. Nothing counts how deeply such evaluations nest: the specialization stack E1106 counts only covers
`generic(...)` specializations, and no other limit bounds compile-time evaluation. Each level of
`f(n + 1)` (or `Nest(Option(T))`) is a new argument, so no memo entry ends the chain, and the evaluator recurses
until it runs out of time or stack.

## Fix (decided)

Count nested compile-time calls per original function, as E1106 counts specializations, and raise E1106 at the
call that would nest the 129th, with the first and current arguments as notes. A test lands with the fix:
`comptime_expect_error` over both reproducers in `tests/generic-instantiation-compat.test.yo` (or a CTFE test
file), failing (hanging) before and passing after.
