# A lend through a static reference is a second-class borrow

**Severity:** S2 — a valid program that returns a static reference it lends (`&G`, `&s(a .. b)` of a static
`str`) from a `-> &(T, static)` function does not compile; the value must travel through a struct field or a
projection result instead

**2026-12-31, yo-b1d, C backend and `--backend llvm`:** half repaired. The module-level case (`the reproducer directory, module-level.yo`) compiles and runs; the `str` range case (`str-range.yo`) is still refused with the same message.

Filed 2026-11-30 by S3b-`str` PR B (lane s3b-b).

VERDICTS-74 rule 3 makes `&G` of an immutable module-level binding, and a projection call whose result origin links
only static arguments, static values. The origin check agrees (a `&(str, static)` field takes `&s(a .. b)` of a
static `s`), but the lend itself stays a second-class borrow (decision 18): it may be written only as a call
argument, a scrutinee, a tuple element or a local borrow, and a local borrow may not be returned.

## Reproducers (PR B stage 1; the v0.2.81 seed reports the same for the first)

`issues/repros/2026-11-30-a-lend-through-a-static-reference-is-second-class/`:

1. `module-level.yo`: `f2 :: (fn() -> &(X, static))({ r := &G; r })`:

   ```text
   error[E0912]: Cannot return the local borrow `r`: it borrows `G` with `&` and is second-class, so it may not cross the function boundary (no return, store, escaping capture or spawn).
   ```

   The body `&G` itself is rejected with "`&G` lends a borrow: it is written as a call argument …, and is not an
   expression of its own".
2. `str-range.yo`: `head :: (fn(s : &(str, static)) -> &(str, static))(&s(usize(0) .. usize(3)))`:

   ```text
   error: `&s(usize(0) .. usize(3))` lends a borrow: it is written as a call argument to a `&T` parameter, as a `match` scrutinee, as a tuple element, or as a local borrow (`y := &s(usize(0) .. usize(3))`), and is not an expression of its own.
   ```

   `H(part : &s(usize(0) .. usize(3)))` with `H :: struct(part : &(str, static))` checks, and so does a `-> &str`
   projection `(fn(s : &str) -> &str)(&s(usize(0) .. usize(2)))`.

## Fix

A lend whose origin is static by rule 3 (its place is a module-level immutable binding, or it is reached through a
static reference) is a reference value, not a local borrow: it may be a function's result, a `:=` initializer that
the function returns, and a stored value. The rest of decision 18's second-class rule is unchanged.
