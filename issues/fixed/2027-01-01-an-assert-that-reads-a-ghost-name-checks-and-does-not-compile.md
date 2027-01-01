# An `assert` that reads a ghost name checks and does not compile

**Severity:** S2 (`yo check` accepts a program that no command can build). **Found:** 2027-01-01 by the Z3 jobs of the v0.2.99 batch, as `E1301` on two fixtures of `tests/spec/fixtures/valid`. **In:** v0.2.98 and before. **Fixed:** v0.2.99.

```yo
{ println } :: import("std/fmt");
{ assert } :: import("std/assert");
f :: (fn(x : i32) -> i32)({
  ghost(prev := x);
  y := (x + i32(1));
  assert(y == (prev + i32(1)));
  y
});
main :: (fn() -> unit)(println(f(i32(3))));
export(main);
```

`yo check` accepted it. `yo compile` of v0.2.98 gave C that does not compile:

```text
use of undeclared identifier '__yo_v_prev'
```

With the C from the lowered bodies alone it was `E1301`, "there is no C for the function"; with a body that has no borrow verdict being an error, `yo check` gave `E1301` as well.

## Cause

`_evaluate_assert_ghost_args` (`src/evaluator/exprs/dispatch.yo`) lets the arguments of an `assert` read ghost names, as a clause may. Its comment said that the assert is not emitted then. Nothing did that since the solver left the builds, and the assert was lowered like any call.

## Fix

An `assert` that cannot run, by the rule of an `ensures` (`why_assert_cannot_run`), lowers to `()`, as the check of a loop's `invariant` does. It is one check: no part of it runs. The run counts it `unchecked` and names it with its place and its reason, and so does `--report`.

`yo compile` also left an `invariant` that reads a ghost name out of the count that `yo check` prints: after the evaluation of a body its scopes are released, and the count asked the released scope. It asks the record now (`scope_variables`).

Test: `tests/cli-cases/an-assert-that-cannot-run-is-counted-unchecked`.
