# A by-value parameter's own place is stored through a reference parameter

**Severity:** S1

**Status:** FIXED

`yo check` accepted a store of a reference into a parameter taken by value, through a parameter that refers to the caller's place:

```yo
f :: (fn(generic(p : Origin), t : &mut Option(&(str, p)), v : String) -> unit)({
  t.* = .Some(v.as_str());
});
```

`v` is dropped when `f` returns, so the caller reads freed memory (AddressSanitizer: `heap-use-after-free`). In v0.2.93, and in every release that has the check. The same with an elided `&` in `t`, `t.push(…)`, `t.v = …`, `t : &mut &(str, p)`, a by-value `self`, a `match` payload of the parameter, through `v2 := &v`, through a `&mut` field of a holder, and `Cell.set`.

## Root cause

`_subset_root_names_into` (`src/evaluator/utils.yo`) names what a stored value holds. For a root at a parameter of the body it gave the origins that the parameter's slot spells, by-value parameters included. `v : String` spells none, so nothing was compared with `p`. A holder `h : H(p)` spells `p`, so the place of `h.s` passed as an origin `p`. `value_origin_names`, which a call compares, had the same reading.

A place of a by-value parameter is a place of the function's frame. `return_check` has judged it so since audit A10.

## Fix

A root whose place is a by-value parameter's own storage (`_is_own_frame_parameter_place`) counts as a local, under the parameter's name: E0912 through a parameter, and its name is compared at a call. What the parameter HOLDS (`h.r`, `v(i)`, `v.pop()`) is the caller's, as before.

At `t : &mut Option(T)` the holder names no origin and nothing is compared, for a parameter as for a local: `issues/fixed/2026-12-24-a-local-is-stored-whole-through-a-parameter-typed-by-a-type-variable.md`, open.

Two right programs are refused now that were accepted, both as they are for a local in place of the parameter, and as the first is in a `return`:

- `t.* = .Some(&h.r.*)` with `h : H(p)` taken by value, where the field `r` is a reference: the reborrow counts as pointing into `h`. Write `t.* = .Some(h.r)`.
- `t.* = v.get(i).copied()` with `v : ArrayList(&(T, p))` taken by value: what `.copied()` returns counts as holding `v`. Write `t.* = .Some(v(i))`, or take `v` by reference.

Tests: `tests/origins/unsound/by-value-param-place-*.yo`.
