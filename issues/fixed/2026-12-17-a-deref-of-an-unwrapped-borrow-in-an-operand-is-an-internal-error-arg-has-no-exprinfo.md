# `assert(l.first().unwrap().* == i32(9), …)` is `error: check_if_function_parameter_matches_argument: arg has no ExprInfo`

**Severity:** S2 — an internal-error message (no code, no help) on a one-line comparison of a lent element, in an `AllowUnsafe` file or a test; the repair (`l.first().copied().unwrap() == …`, or a `match`) is not suggested.

- Filed: 2026-12-17 by lane `v91-std-filler`, found while writing the `PriorityQueue.peek` test row.
- Status: fixed 2026-12-23, v0.2.93, by #2666. Reproduced on the tree binary built from `2849db18a` plus the lane's std.
- No duplicate: no doc under `issues/` quotes "arg has no ExprInfo" with `unwrap().*`.

## Reproducer

`tmp/fixme.yo` (`unwrap` needs the pragma outside a test file):

```yo
pragma(Pragma.AllowUnsafe);
{ assert } :: import("std/assert");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn() -> unit)({
  mut(l) := ArrayList(i32).new();
  l.push(i32(9));
  assert(l.first().unwrap().* == i32(9), "top");
});
export(main);
```

```text
error: check_if_function_parameter_matches_argument: arg has no ExprInfo
  --> tmp/fixme.yo:7:28
  |
7 |   assert(l.first().unwrap().* == i32(9), "top");
  |                            ^
```

`PriorityQueue.peek().unwrap().*` is the same. `.copied().unwrap()` in the same position checks.

## Root cause

The `.*` arm for a place whose type is a reference (`_evaluate_property_access_node`, `src/evaluator/exprs/property-access.yo`) took a written `.*` only on a name, a field read or another `.*`. On any other expression that yields a reference, a call such as `o.unwrap()`, no arm applied, the property lookup looked for a field named `*`, and the node was left without an `ExprInfo`. #2666 widened the arm to every operand that is not a projection call.

## Test

`tests/collections/array-list.test.yo` ("get, first and last lend") asserts `nums.first().unwrap().* == i32(9)`; `tests/collections/priority-queue.test.yo` reads `pq.peek().unwrap().*`.
