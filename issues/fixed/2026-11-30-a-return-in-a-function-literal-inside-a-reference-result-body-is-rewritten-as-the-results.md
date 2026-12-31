# A `return` in a function literal inside a reference-result body is rewritten as the result's

**Severity:** S2 — a valid program is rejected: the body of a `-> &T` function that applies a nested function literal with a `return(...)` in it fails to transpile, and `yo compile` stops with a FATAL at run time of the compiler's output.

- Filed: 2026-11-30, found by lane e0b (ERRORS_AS_VALUES E-0b) while writing the contract wrapper's own walk.
- Status: fixed 2026-12-31.

## Reproducer

`issues/repros/2026-11-30-a-return-in-a-function-literal-inside-a-reference-result-body-is-rewritten-as-the-results.yo`:

```yo
{ println } :: import("std/fmt");
Holder :: struct(v : i32);
get :: (fn(h : &Holder) -> &i32)({
  f := (fn(y : i32) -> i32)({
    if(y > i32(0), {
      return(y);
    });
    i32(0)
  });
  _z := f(i32(1));
  &h.v
});
main :: (fn() -> unit)({
  h := Holder(v : i32(7));
  println(`${get(&h).*}`);
});
export(main);
```

`yo check` says `evaluator OK`; `yo compile` (v0.2.81, its bundled std, 2026-11-30) builds a binary that aborts:

```text
yo: FATAL: reached yo_id_17569706552188926981000000, whose body failed to transpile - its definition-time evaluation failed and was swallowed. Re-run `yo check` with YO_DEBUG_SWALLOW=1 to see the original error.
```

rc 134. The control, the same program with `i32(5);` in place of `return(y);`, prints `7`.

## Root cause

`_projection_returns` (`src/expr.yo`) rewrites the results of a body with a reference result, and stopped only at `x => e` and `x -> e`
(`is_function_boundary_arrow`). It went into an applied literal, `(fn(...) -> R)(body)`, and rewrote that function's own
`return`.

## Fix

It stops at every function literal (`is_function_literal`), and so do the five walks of `src/expr-traversal.yo` that had the same gap.

## Test

`tests/nested-return-in-reference-result.test.yo`.
