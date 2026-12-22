# A box over a local's reference returned under a spelled result origin is accepted

**Severity:** S1 — memory safety: with B1's `Box(&T)` open, `_mk(xs : &i32) -> Box(&(i32, xs))`
returning `Box.new(&y)` over its local `y` checked clean, so the caller read freed stack memory.

Found 2026-12-20 by lane `v91-cells-b1` (v0.2.91 N2 B1) on its own stage 1 (`17b27527f0`), by the
G-B row `tests/origins/unsound/b1-box-ret-local.yo` and the corpus row `box-ret-local`, before the
branch merged. It never reached develop: there `Box(&T)` is E0909 (the cell wall B1 opens).

## Reproducer

```yo
_mk :: (fn(xs : &i32) -> Box(&(i32, xs)))({
  y := i32(2);
  Box.new(&y)
});
main :: (fn() -> unit)({
  x := i32(1);
  b := _mk(&x);
  _ := b.*.*;
  ()
});
export(main);
```

`yo check` passed it (rc 0, no error). The same function with `return(Box.new(&y))`, or with
`b := Box.new(&y); b` as its tail, passed too. `Box(&i32).new(&y)` (the type argument written) and
a binding `b := Box.new(&y)` followed by a write to `y` were rejected as they should be (E0912,
E0911).

## Root cause

The return rule (`return_check`, `src/evaluator/utils.yo`) reads the result's roots from
`origin_of`, whose R-CALL computes a call's roots from `_origin_carrying_roots_shallow` and
`projection_call_root_args`. In return position the callee's specialization takes `T` from the
function's result type, so the call's result spells the caller's origin, `Box(&(i32, xs))`, which no
parameter of `Box.new` names (origins never specialize into the parameter slots). Both walks then
read the lend `&y` at the by-value slot `value : T` as "not in the result's origin":
`_call_origin_mode` answered 1 (skip), and `projection_call_root_args` carries an argument through
such an unmatched origin only when its type carries one — and it read the type of the lent PLACE
(`y : i32`) rather than of the value the slot receives (`&y`). The result held nothing, so the
return rule saw no local.

## Fix

A lend at a by-value slot is carried at its own place, in the lend's mode, when the result holds
that slot: an origin the specialized result spells, one no parameter matches, or a binder the result
holds (`projection_call_root_args`' `p_lend`); the shallow walk reads such a lend as mode 0 when the
result's origin is unmatched (`oc_unmatched`). Both in `src/evaluator/utils.yo`.

Tests: `tests/origins/unsound/b1-box-ret-local.yo` (tail form) and the corpus row
`tests/origins/corpus/box-ret-local.yo` (`return(...)` form), both E0912 after the fix and accepted
before it on the B1 stage 1.
