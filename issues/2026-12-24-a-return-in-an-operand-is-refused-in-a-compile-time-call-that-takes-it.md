# A `return` inside an operand or a `::` is refused in a compile-time call that takes it

**Severity:** S3 (a valid program is refused, with a message that names the wrong reason)

**Status: OPEN.** Found 2026-12-24 beside the `??` operator (v0.2.94).

## Reproducer

```yo
f :: (fn(comptime(o) : Option(i32)) -> comptime(i32))({
  v :: match(o, .Some(x) => x, .None => return(i32(-1)));
  v + i32(1)
});
main :: (fn() -> unit)({
  comptime_assert(f(.None) == i32(-1), "returned");
});
export(main);
```

```text
error: Cannot assign "match" expression to variable when all cases contain "return" statements. Consider using the "match" result directly without assignment, or ensure at least one case doesn't return.
```

`f(.Some(4))` is accepted, and so is the same function at run time, with `:=`. In operand position the `return`'s value
is taken for the operand's:

```yo
g :: (fn(comptime(o) : Option(i32)) -> comptime(bool))(match(o, .Some(x) => x, .None => return(false)) > i32(0));
main :: (fn() -> unit)({
  comptime_assert(!g(.None), "returned");
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types: "bool" and "i32"
```

`o ?? return(…)` and `try(o)` fail the same way in both positions: `Right-hand side contains "return" from function.`
for the `::`, and the type of the returned value for the operand. (With a returned value of the operand's own type,
`match(o, …, .None => return(i32(-1))) + i32(1)`, the operand form gives the right result.)

## Cause

At a compile-time call the `match` is decided, so only the arm that returns is left, and its type is the returned
value's. The enclosing expression then checks that type as an operand's, and
`throw_rhs_contains_control_flow_expression_error` (`src/evaluator/exprs/assignment.yo`) refuses the `::`. Both are
right for the body as it is written. For a body under a compile-time call it is the arm that was taken: the `return`
should end the call with its value.

## Fix

Where a compile-time call evaluates the body, an operand that leaves ends the evaluation of the statement around it,
and the block, with that `return`'s value, before its type is looked at.
