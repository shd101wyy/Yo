# A `dyn(&v)` projection result loses its expected type

**Severity:** S2 — `(fn(z : &mut Zoo) -> &mut Dyn(Bump))(dyn(&mut z.c))` is rejected ("the Dyn it builds is
named by the type its position expects"), so `tests/dyn-pointer-kinds.test.yo` fails to compile (33 of 33 tests
not run).

Found 2026-12-14 by a second reader of lane `v0289/armref` (head `4af8e4677`), confirmed by running it. Develop is
not affected: it marks no call result leaf.

## Reproducer

`tests/dyn-pointer-kinds.test.yo:159`:

```yo ignore
_ret_mut :: (fn(z : &mut Zoo) -> &mut Dyn(Bump))(dyn(&mut z.c));
```

```text
error: `dyn(&v)` builds a `&Dyn(...)`, and the Dyn it builds is named by the type its position expects.
    --> tests/dyn-pointer-kinds.test.yo:159:50
    |
159 | _ret_mut :: (fn(z : &mut Zoo) -> &mut Dyn(Bump))(dyn(&mut z.c));
    |                                                  ^^^
help: pass it where a `&Dyn(Trait)` is expected, or annotate the binding: `(d : &Dyn(Trait)) = dyn(&v)`
```

## Root cause

P8b marks a projection's result leaf written as a call (`_is_projection_call_leaf`, `src/expr.yo`) and
`evaluate_address_call` (`src/evaluator/builtins/ptr-fns.yo`) evaluates the marked call with the expected type
cleared, so a projection call binds its binders from its arguments. The marking excluded a fixed list of
names (`unsafe`, `comptime`, `__yo_*`), not `dyn`: `dyn(&mut z.c)` was marked, and `_evaluate_dyn_over_lend`, which
names the Dyn from the expected type, found none. `upcast` had the same exposure, and the body check's
`ub_dyn_lend_body` read the marker's id, which carries no unsize-reference mode.

## Fix

Fixed 2026-12-14 on `v0289/armref`. A call is a call result leaf only when its head can reach a binding: not an
operator, and not a compiler form — a head the evaluator reaches by spelling before any binding
(`is_builtin_call_head_name`, the names E0407 keeps from being bound: `dyn`, `upcast`, `unsafe`, `return`, the
unit `()`), the keyword form `comptime(...)` (not in that list, so excluded by name as before), or a name in the
reserved `__yo_` namespace. The fixed list is replaced by that rule; `recur`, being in the list, is no call leaf
either: a recursive projection written with `recur` is rejected before and after
(`issues/fixed/2026-12-14-a-recursive-projection-written-with-recur-is-rejected.md`). A compiler form is evaluated as written under its
position's expected type, and the body check sees the `dyn` node itself.

## Test

`tests/dyn-pointer-kinds.test.yo` (fails to compile before, 33 of 33 pass after).
