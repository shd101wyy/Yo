# `assert(l.first().unwrap().* == i32(9), …)` is `error: check_if_function_parameter_matches_argument: arg has no ExprInfo`

**Severity:** S2 — an internal-error message (no code, no help) on a one-line comparison of a lent element, in an `AllowUnsafe` file or a test; the repair (`l.first().copied().unwrap() == …`, or a `match`) is not suggested.

- Filed: 2026-12-17 by lane `v91-std-filler`, found while writing the `PriorityQueue.peek` test row.
- Status: open. Reproduces on the tree binary built from `2849db18a` plus the lane's std.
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

Not investigated. The `.*` of an `Option(&T)`'s `unwrap()` result is an operand of `==` inside a call argument; the deref node reaches `check_if_function_parameter_matches_argument` without an `ExprInfo`, so a reference-deref rewrite (`.*` on a call result, `note_projection_call_deref`) seems to be skipped on this path. Other tests write `x.cloned().unwrap().* == …` (`tests/rc.test.yo`), where the receiver is an owned `Rc`.

## Test

Lands with the fix: `tests/collections/array-list.test.yo`, a row asserting `l.first().unwrap().* == i32(9)` and the same on `PriorityQueue.peek()`.
