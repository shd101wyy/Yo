# A dropped trial record was the body that codegen emits

**Severity:** S1
**Status:** fixed before it was released: it was only ever on the branch of `v97-scope-release`
**Found by:** batch 2's round, `yo test tests/trait-default-order.test.yo tests/trait-default-origin-impl.test.yo --together`

## What happened

`yo compile` keeps one `ExprInfo` table to its end. To keep it small, the branch dropped the entries of bodies that "no emission
reads". Two of its rules were wrong, and the function was then emitted as a stub that aborts:

```
yo: FATAL: reached fn_yo_id_12332301905868369363469001, whose body failed to transpile
```

1. **A member of an impl with binders is not always emitted as an instance.** `impl(generic(p : Origin), Single(p), …)` has no open
   type, and neither has a default `(least : (fn() -> i32)) ?= (() -> i32(100))`. They are evaluated where they are written and
   emitted from those nodes. The rule looked at the binders of the impl.
2. **A trial's nodes are not always the trial's alone.** A generic function that declares a type with methods registers them while
   its trial runs. Each instance finds them by the type, so the bodies that codegen emits are the ones in the trial's clone of the
   function.

A file that is checked as the entry hid the first fault, because only imported modules were dropped.

```yo
{ assert } :: import("std/assert");
Tr :: trait(size : (fn(self : &Self) -> i32));
declares_a_type :: (fn(generic(T : Type), _x : T, n : i32) -> i32)({
  S :: struct(a : i32);
  impl(S, Tr(size : (self -> self.a)));
  S(a : n).size()
});
test("the second rule", assert(declares_a_type(i32(1), i32(4)) == i32(4), "the size"));
```

## The fix

`forget_trial_records` (`src/expr-info.yo`) is the only place that drops entries, and it goes by what the evaluator did, not by binders:

- it runs where a definition is deferred. The evaluator decides there that every call evaluates a clone of the body;
- it stops at each function literal in the body. Codegen emits functions, so what it can reach of a trial lies in one.

`YO_DROPPED_RECORDS=1` makes codegen stop at a function whose body's entries were dropped, with the position.

Test: `tests/trial-records-of-an-import.test.yo`.
