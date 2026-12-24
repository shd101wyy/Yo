# A capture-list entry is read after a later entry wrote its place

**Severity:** S1 — wrong value in safe code, with no diagnostic.

**Status:** fixed in v0.2.93. v0.2.92 has the bug. **Found:** 2026-12-23 by the `ir-decisions` lane, reading `src/codegen/exprs/closures.yo` at
`177afb9393`; run on `coord-logs/v93/s1/k2-b`.

## Reproducer

```yo
{ println } :: import("std/fmt");
bump :: (fn(x : &mut i32) -> i32)({
  x.* = (x.* + i32(10));
  x.*
});
run :: (fn(f : Impl(Fn() -> unit)) -> unit)(f());
main :: (fn() -> unit)({
  (mut(i) : i32) = i32(1);
  run({ a : i, b : bump(&mut i) }() => println(`a ${a} b ${b}`));
  t := (i, bump(&mut i));
  println(`t ${t.0} ${t.1}`);
});
export(main);
```

Prints `a 11 b 11`; `a` is 1 by left-to-right evaluation. The tuple beside it, built from the same two operands,
prints `t 11 21`, which is right.

## Cause

`generate_closure_construction` renders each entry's initializer into one compound literal and never calls
`sequence_operand`, which every other operand loop (calls, constructors, tuples, arrays, operators) does. The later
entry's call becomes a statement of its own before the literal, so the earlier entry's plain read runs after it.

## The other capture literals

The same program shape prints the same wrong value (run, `ir-decisions-probes/p8.yo`) for:

- `io.async({ a : i, b : bump(&mut i) }(e : Io) => …)` with no `await` in the body, and with one
  (`_build_async_capture_struct_literal`, `src/codegen/exprs/async.yo`);
- `coro({ a : k, b : bump(&mut k) }(x : i32) => …)` (`generate_gen_expr`, `src/codegen/exprs/gen.yo`, through the same
  function). `gen` was not run.

`gen` prints the same wrong value (`tests/capture-list-order.test.yo`).

## A second cause: the entries ran in the order of a hash map

The capture struct's fields are the entries of a `HashMap(String, FuncCapturedVarInfo)`
(`src/evaluator/values/anonymous-function.yo`), in its iteration order, and both emitters evaluated the entries field by
field. So the entries' names decided the order of their side effects:
`{ zeta : say("1", 1), alpha : say("2", 2), mid : say("3", 3), y : say("4", 4) }() => …` printed 2, 4, 3, 1.

## Fix

`capture_list_entry_codes` (`src/codegen/exprs/other-fn-call.yo`) generates every entry in the order written and passes
each by-value entry through `sequence_operand`; the closure, `io.async`, `gen` and `coro` literals then only place the
codes in their fields. Test: `tests/capture-list-order.test.yo`.
