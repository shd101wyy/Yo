# A compile-time variable assigned inside a run-time branch or loop is written once, while compiling

**Severity:** S1 — silently wrong results: an accepted program computes a wrong value. No memory is unsafe.

**Status:** OPEN. Found 2026-12-30 with the released v0.2.97, in an audit of every use of `::` and `:=`; the code at the sites named is the same at `253790f0e2`.

**Program:**

```yo
{ println } :: import("std/fmt");
zero :: (fn() -> i32)(i32(0));
main :: (fn() -> unit)({
  mut(c) :: i32(1);
  n := zero();
  if(n > i32(100), {
    c = i32(5);
  });
  println(`${c}`);
});
export(main);
```

**Output:** `yo check` passes; `yo compile` and run prints `5`. The branch never runs (`n` is 0). With a loop,
`mut(c) :: i32(1); mut(i) := i32(0); while(i < i32(3), { c = (c + i32(1)); i = (i + i32(1)); });`
prints `2`, not `4`.

**Expected:** an error at `c = i32(5)`: the assignment stands under a condition (or in a loop) that the compiler
does not evaluate, so it cannot be done while compiling.

**Cause, as far as known:** an assignment of a compile-time value to a `mut(x) ::` binding is performed when the
evaluator visits the statement, whatever control flow encloses it. E0918 (`E_COMPTIME_BINDING_RUNTIME_WRITE`, the
fix of `issues/fixed/2026-10-15-a-module-level-comptime-constant-can-be-assigned-at-runtime.md`) fires for a
run-time value and for a constant declared outside the body; a compile-time value written to the body's own
`mut(x) ::` is the case the instructions list as legal ("a body's `mut(a) :: 1; a = 2;`"). `while` already refuses
a condition over compile-time variables without `comptime(...)` ("…cannot change inside a runtime loop"); the
body's writes have no such check. The check belongs where the assignment is evaluated
(`src/evaluator/exprs/assignment.yo`, beside the E0918 sites): refuse when an enclosing `cond`/`match` arm or
`while` body is not evaluated at compile time.
