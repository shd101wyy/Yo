# A reference reached through a live `&mut` local borrow by a nested or an arm's projection call is E0911

**Severity:** S2. A correct program is rejected: binding the result of `bump(bump(h))`, or of a `cond`/`match`
whose arm calls `bump(h)`, is E0911 when `h` is a local `&mut` borrow, while `t := bump(h)` is accepted.

Found 2026-12-13 by the v0.2.89 lane `rf1b` (`armref`), while writing run tests for
`issues/fixed/2026-12-12-a-match-arm-or-block-cannot-yield-a-reference-value.md`. It reproduces on the
`rf1bfix` build (`5e41b5ecb`), before that fix, and after it.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
_S :: struct(n : i32);
bump :: (fn(s : &mut _S) -> &mut _S)({
  s.n = (s.n + i32(1));
  s
});
main :: (fn() -> unit)({
  mut(s) := _S(n : i32(0));
  c := (s.n == i32(0));
  h := &mut s;
  t := cond(c => bump(h), true => bump(bump(h)));
  t.n = (t.n + i32(5));
  assert(s.n == i32(6), "through h");
});
export(main);
```

```text
error[E0911]: Cannot borrow with `&mut` `s` here: `h` borrows `s` with `&mut` and is still live, and a `&mut` borrow is exclusive: while it is live, `s`, the places inside it and the places containing it are reached only through `h`.
```

`t := bump(bump(h))` alone gives the same error. `t := bump(h)` is accepted, and so is every row with `h` a
`&mut` parameter instead of a local borrow.

## Root cause

`_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`) computes the places a projection
binding borrows. For a direct call it walks the call's root arguments: a reference binding passed to a `&mut`
parameter is borrowed itself (`t` freezes `h`, a reborrow through it). Two shapes take another route, R-CALL's
`origin_of`, which looks through `h` to the place it borrows:

- a computed reference argument (`bump(h)` inside `bump(...)`, `is_computed_reference_operand`);
- a result-chain leaf (`_chain_leaf_roots`, one per `cond`/`match` arm value or block tail).

The binding then borrows `s` a second time while `h`'s own borrow of `s` is live. Under a parameter `h` the
origin is `h`'s own place, so there is no conflict.

## Fix direction

A place reached through a live reference binding is reached through that binding. The binding borrows the
reference binding (as the direct call does), or it takes over the binding's loan (as a moved `&mut` leaf does,
`chain_held`). `origin_of` alone cannot tell the two cases apart, so the R-CALL route needs the argument it went
through.

## Test

To add with the fix: the reproducer and `t := bump(bump(h))` as run tests in
`tests/origins/reference-read-rule.test.yo`, next to "A chain mixing a reference binding and a projection call
binds the reference", whose functions take `h` as a parameter until then.

## Fix

`_bind_projection_result` (`src/evaluator/exprs/initialization-assignment.yo`) walks a nested projection call, and a
result-chain leaf that is a projection call, as it walks the direct call: the inner call's root arguments
(`projection_call_root_args`) join the binding's roots (`_push_projection_call_roots`), so a reference binding passed on
is borrowed itself, a reborrow through it, as `t := bump(h)` borrows `h`. A later use of `h` while the result lives is
E0911 against the result's borrow of `h`, as for the direct call.

The walk applies when every argument the inner call is rooted at is a place of the binding's scope or another
projection call (`_projection_call_walkable`). A call through a block-local reference binding (`t := { h2 := &mut s;
bump(h2) }`), or one rooted at a temporary or at no argument, keeps R-CALL's `origin_of`, which looks through the
bindings it passes: there the binding outlives the reference binding, so it takes over what that binding borrows.
R-TEMP's check on the inner call's origin runs first, unchanged.

Test: "A nested or an arm's projection call through a local &mut borrow reborrows through it" and
`_rr_nested_freezes` (E0911) in `tests/origins/reference-read-rule.test.yo`.
