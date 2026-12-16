# `try` inside a function that returns a compile-time value is E1104, pointing at a `:=` the user did not write

**Severity:** S3 — a `Result`-returning function that `try`s cannot be written for compile-time evaluation, and the diagnostic's repair ("replace `:=` with `::`") names a binding that is not in the source.

- Filed: 2026-12-17 from the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §8, F1; MJ23). The Yo claims of that study were checked on develop `f61993440` with seed v0.2.89; this reproduction is on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.
- Status: open. Related, not a duplicate: `issues/2026-11-24-e1104-says-a-compile-time-local-is-still-mutable-but-it-needs-mut.md` (E1104's text for a binding the user did write).

## Reproducer

`tmp/fixme.yo` (probe `m10e.yo`):

```yo
{ assert } :: import("std/assert");
R :: Result(i32, i32);
parse :: (fn(comptime(n) : i32) -> comptime(R))(
  cond((n > i32(0)) => R.Ok(n), true => R.Err(n))
);
twice :: (fn(comptime(n) : i32) -> comptime(R))({
  v :: try(parse(n));
  return(R.Ok(v * i32(2)));
});
V :: match(twice(i32(3)), .Ok(v) => v, .Err(_) => i32(0));
comptime_assert(V == i32(6), "6");
main :: (fn() -> unit)({
  assert(V == i32(6), "6");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (the kebab-case file-name warning of the probe name is left out):

```text
error[E1104]: `:=` declares a runtime variable, but this is the body of a function that returns a compile-time value; declare the local with `::` (it is still mutable).
  --> tmp/mojo/m10e.yo:8:19
  |
8 |   v :: try(parse(n));
  |                   ^^
help: replace `:=` with `::`
help: run `yo explain E1104` for more information
```

The span is the closing parenthesis of `try(...)`; line 8 has `::` and no `:=`. The same program written with dot variants (probe `m10.yo`) gives the identical error.

## Root cause

`try` is lowered at evaluation to `{ __yo_try_s_K := e; __yo_try_match(__yo_try_s_K) }` (`src/evaluator/builtins/try.yo:284`). In a function that returns a compile-time value, a `:=` declaration is refused by E1104 (`src/evaluator/exprs/initialization-assignment.yo:2823`), and the synthesized scrutinee binding trips it. The error is reported at the position the lowering inherited, and its repair would rewrite source text that has no `:=`.

## Fix direction

Declare the synthesized scrutinee as a compile-time local (the `::` form) when the enclosing function returns a compile-time value, so `try` works there and the check never reports a binding the user did not write. If `try` is meant to be unavailable in such bodies, the refusal gets its own code and message naming `try`.

## Test

Lands with the fix: a row in `tests/comptime-option-result.test.yo` for `twice` above (`V == 6`, and a `.Err` case reaching the `Err` arm at compile time).
