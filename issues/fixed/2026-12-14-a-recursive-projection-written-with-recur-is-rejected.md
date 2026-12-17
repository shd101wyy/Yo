# A recursive projection whose result is `recur(...)` is rejected

**Severity:** S2 — `-> &T` / `-> &mut T` functions cannot recurse through `recur`; naming the function itself
works, so the workaround is to call it by name.

Found 2026-12-14 on lane `v0289/armref` while settling the second reader's Q2: `recur` is in
`builtin_call_head_names`, so P8b no longer marks a `recur(...)` result leaf as a projection call. The marking does
not matter: the program is rejected with and without it, and by develop.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
last_mut :: (fn(xs : &mut ArrayList(i32), i : usize) -> &mut i32)(
  cond(
    ((i + usize(1)) >= xs.len()) => xs.index_mut(i),
    true => recur(xs, i + usize(1))
  )
);
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  xs.push(i32(1));
  m := last_mut(&mut xs, usize(0));
  m.* = i32(2);
});
export(main);
```

Lane `v0289/armref` (both before and after the call-leaf rule change, `4af8e4677` and `d89f992ff`):

```text
error[E0601]: Incompatible types:
- Previous: *(i32)
- Current : i32
  --> q2.yo:5:13
  |
5 |     true => recur(xs, (i + usize(1)))
  |             ^^^^^
```

Develop (seed `yo 0.2.88`): `error: Raw pointer values are not available in safe code: 'cond(...)' has type
'*(i32)'.` The same function with `last_mut(xs, (i + usize(1)))` in place of `recur(...)` is accepted (and its
`-> &i32` and block-tail twins too).

## Root cause

`evaluate_recur` (`src/evaluator/exprs/recur.yo`) types the call with the function's declared result read as a
value (`i32` for `-> &mut i32`), and `projection_call_mode_of` (`src/evaluator/utils.yo`) reads a call's projection
mode from its callee's function type, which a `recur` node does not carry. So a `recur(...)` leaf is neither lent
on as a projection call (`&f(x)`) nor typed as the reference, and the arms disagree (`*(i32)` against `i32`). A
projection call's origin also needs its root arguments (`projection_call_root_args`), which take the callee's
parameter modes; `recur` would need the enclosing function's.

## Fix direction

Treat `recur(...)` inside a projection as a call of the enclosing function: give it the enclosing function type
for `projection_call_mode_of` and `projection_call_root_args`, mark it as a projection call leaf in
`_is_projection_call_leaf` (`src/expr.yo`), and add the reproducer and its `-> &T` twin as a test.

## Fix

`recur(...)` is a call of the enclosing function, and is now one everywhere a projection call is read:

- `evaluate_recur` (`src/evaluator/exprs/recur.yo`) records the enclosing function's type as the call's callee type
  (`record_method_callee_type`, the side table a receiver-dispatched method call uses), so
  `projection_call_mode_of` and `projection_call_root_args` read a projection's `recur` as a projection call rooted at
  the arguments of the function's own reference parameters;
- `_is_projection_call_leaf` (`src/expr.yo`) marks a `recur(...)` result leaf as a projection call (P8b), the one
  builtin head that is a call;
- `generate_recur` (`src/codegen/exprs/recur.yo`) emits a projection's `recur` as the place `(*f(args))`, as a call by
  the function's name is, never a `T` temporary.

Test: "A projection recursing through recur is a projection call" in `tests/origins/reference-read-rule.test.yo`
(the reproducer, its `-> &T` twin and a block-tail `recur`).
