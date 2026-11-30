# A `return` in a function literal inside a reference-result body is rewritten as the result's

**Severity:** S2 — a valid program is rejected: the body of a `-> &T` function that applies a nested function literal with a `return(...)` in it fails to transpile, and `yo compile` stops with a FATAL at run time of the compiler's output.

- Filed: 2026-11-30, found by lane e0b (ERRORS_AS_VALUES E-0b) while writing the contract wrapper's own walk.
- Status: open.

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

Inferred from the walk, not traced in the evaluator: `rewrite_projection_tails` (`src/expr.yo`) rewrites every result position of a reference-result body, `return(...)` included, into the marked `addr_of(place)`, and `_projection_returns` stops only at `is_function_boundary_arrow`. That predicate recognizes `x => e`, `x -> e` and a callee whose head is `fn(...)`, but an applied literal `(fn(y : i32) -> i32)(body)` has the infix `->` as its callee (`_lb_fn_literal_binds` in `src/evaluator/utils.yo` documents the shape), so the walk enters the nested body and rewrites the literal's own `return(y)` as the outer function's result. The other walkers that stop at `is_function_boundary_arrow` (`expr_tree_contains_return`, `evaluated_body_contains_unwind`, `all_paths_unwind` in `src/expr-traversal.yo`) share the gap. E-0b's contract walks use their own predicate, `_is_function_literal` in `src/evaluator/builtins/contracts.yo`, which adds the applied-literal shape; making `is_function_boundary_arrow` recognize it would fix every caller.

## Fix

None yet.

## Test

None yet: the fix lands with a test that compiles and runs the reproducer.
