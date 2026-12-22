# `return(.None)` in an arrow member that inherits an `ensures` is "Failed to infer enum variant type"

**Severity:** S2: a valid program is refused. It compiles when the trait states no `ensures`, and when the member is a `fn(...)` literal.

Found 2026-12-22 by lane v93-inherited-yields; the same on develop at `7d40b75293` and with a tree compiler at `2b66e1e3ec`.

## Reproducer

```yo
{ println } :: import("std/fmt");
T :: trait(m : (fn(self : &Self, ensures(r.is_some())) -> (r : Option(i32))));
impl(
  i32,
  T(
    m : (
      (self) -> {
        if(self.* == i32(1), return(.None));
        .Some(i32(1))
      }
    )
  )
);
main :: (fn() -> unit)({
  x := i32(1);
  println(`${x.m().is_some()}`);
});
export(main);
```

```text
error: Failed to infer enum variant type.
  |
  |         if(self.* == i32(1), return(.None));
  |                                     ^
```

Expected: it compiles, and the call stops at `ensures failed: …`.

## Root cause

Not traced to a line. `wrap_function_body_with_contracts` (`src/evaluator/builtins/contracts.yo`) binds the returned
value to a name to read it in the clause. A `fn(...)` literal spells its result type, which the binding takes; an
arrow function spells none, so the bare variant meets a binding with no type.

## Fix direction

`__yo_step_type(returned)` (`src/evaluator/builtins/gen.yo`) names the type the member's slot spells, for the same gap
in the per-step clauses. The binding of an `ensures` can use the slot's result type the same way.

## Test

The reproducer as a run-time case beside `tests/contracts-inherited.test.yo`, with a member that keeps the clause.
