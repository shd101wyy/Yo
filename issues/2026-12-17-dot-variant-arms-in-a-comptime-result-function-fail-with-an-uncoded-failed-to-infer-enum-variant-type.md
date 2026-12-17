# Dot-variant arms in a function that returns `comptime(Result(i32, i32))` fail with an uncoded "Failed to infer enum variant type"

**Severity:** S3 — the same `cond` body checks as a run-time function; the compile-time form is refused with a message that carries no code and a help line that does not apply.

- Filed: 2026-12-17 from the Mojo study (`plans/backlog/MOJO_ADOPTION_CANDIDATES.md` §8, F2; MJ23). The study's claims were checked on develop `f61993440` with seed v0.2.89; reproduced on `yo 0.2.89` (a stage 1 of `92858b5c8`) with this tree's `std`.
- Status: open.

## Reproducer

`tmp/fixme.yo` (probe `m10b.yo`):

```yo
{ assert } :: import("std/assert");
parse :: (fn(comptime(n) : i32) -> comptime(Result(i32, i32)))(
  cond((n > i32(0)) => .Ok(n), true => .Err(n))
);
twice :: (fn(comptime(n) : i32) -> comptime(Result(i32, i32)))(
  match(parse(n), .Ok(v) => .Ok(v * i32(2)), .Err(e) => .Err(e))
);
V :: match(twice(i32(3)), .Ok(v) => v, .Err(_) => i32(0));
W :: match(twice(i32(-3)), .Ok(v) => v, .Err(e) => e);
comptime_assert(V == i32(6), "6");
comptime_assert(W == i32(-3), "-3");
main :: (fn() -> unit)({
  assert(V == i32(6), "6");
});
export(main);
```

`yo check tmp/fixme.yo --std-path ./std` (the kebab-case file-name warning is left out):

```text
error: Failed to infer enum variant type.
  --> tmp/mojo/m10b.yo:4:24
  |
4 |   cond((n > i32(0)) => .Ok(n), true => .Err(n))
  |                        ^
help: name the enum: `MyEnum.Variant(...)`, annotate the binding: `(x : MyEnum) = .Variant(...)`, or return the value directly
```

Control (probe `m10c.yo`): the same `cond` body in a run-time function, `parse :: (fn(n : i32) -> Result(i32, i32))(cond((n > i32(0)) => .Ok(n), true => .Err(n)))`, checks clean. Spelling the enum (`R.Ok(n)`, probe `m10e.yo` above) avoids this error.

## Root cause

The expected type of the `cond` arms comes from the declared result. For `-> Result(i32, i32)` it is the enum, so a dot variant resolves. For `-> comptime(Result(i32, i32))` the result is wrapped in the compile-time marker and the arm's expected type is not unwrapped, so the dot variant has no enum to resolve against. The refusal is raised in `src/evaluator/exprs/property-access.yo:960`, `:976` and `:1065`; none of those messages carries a code. (The unwrapping site was not located; this is the reading from the probes.)

## Fix direction

Unwrap `comptime(T)` when the declared result is used as the expected type of the body's tail and `return` arms, and give the three "Failed to infer enum variant type" messages a code with an `yo explain` page.

## Test

Lands with the fix: a row in `tests/comptime-option-result.test.yo` for `parse` and `twice` above, and a `tests/cli-cases/` case for the coded message on a genuinely uninferable `.Variant`.
