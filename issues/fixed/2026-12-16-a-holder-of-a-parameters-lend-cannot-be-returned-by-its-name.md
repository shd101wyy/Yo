# A holder of a parameter's lend cannot be returned by its name

**Severity:** S2 — a valid program is rejected: a local bound to a value that borrows only what a reference parameter refers to cannot be the function's result, though the same value written as the result is accepted.

Found 2026-12-16 by lane `v90-gen-capture` (Claude Opus 5.5) while writing the positive controls of
`issues/fixed/2026-12-15-a-local-generator-does-not-freeze-the-places-its-capture-list-borrows.md`. It reproduces on
the stage 1 of `v0290/gen-loan` (`4bf228f63`) and of `v0290/gen-capture`. The same shape fails for a struct holder,
a generator bound from a call (`q := _push_len(xs); q`) and a local generator (`g := gen({ ys : &mut xs.* }() => …); g`).

## Reproducer

`issues/repros/2026-12-16-a-holder-of-a-parameters-lend-is-returned-by-name.yo`:

```yo
{ ArrayList } :: import("std/collections");
H :: struct(r : &mut ArrayList(i32));
f :: (fn(xs : &mut ArrayList(i32)) -> H)({
  h := H(r : &mut xs.*);
  h
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(i32).new();
  h := f(&mut xs);
  h.r.push(i32(1));
});
export(main);
```

`yo check`:

```text
error[E0912]: Cannot return the local borrow `h`: it borrows `xs` with `&mut` and is second-class, so it may not cross the function boundary (no return, store, escaping capture or spawn).
  --> issues/repros/2026-12-16-a-holder-of-a-parameters-lend-is-returned-by-name.yo:5:3
  |
5 |   h
  |   ^
help: read the value out first — copy it into an owned local (`v := h;`) and return that, or return the value of an operation on it (`return((h + i32(0)))` for a scalar)
```

With the result written as `H(r : &mut xs.*)` instead of `h := …; h` the program checks clean, and `return_check`
accepts it: its origin names only the parameter `xs`, which the elided result origin covers.

## Root cause

`bind` registers a holder's loans as local-borrow entries under the holder's name, the same table a reference binding
`y := &mut x` uses. The function-result escape check (`local_borrow_result_borrow_of`, from `begin.yo`'s `return` and
result-chain paths) finds an entry for `h` and rejects it as a second-class borrow (decision 18 rule 1). It does not
tell a reference binding, which is the borrow itself, from a holder, whose value carries an origin that `return_check`
judges. `issues/fixed/2026-12-14-an-ensures-on-a-function-returning-a-mut-holder-is-e0912-on-the-hidden-result.md` is the
same check reached through a contract wrapper's hidden binding.

## Test

The reproducer as a positive program (`tests/origins/unsound/…-pos.yo`, or a test in `tests/local-borrows.test.yo`)
that fails before the fix and checks after. A holder of a local's lend returned by name stays E0912.

## Fix

Fixed 2026-12-16 on `v0290/gen-capture`, where the generator fix made the shape common: a generator that borrows a
parameter (`g := gen({ ys : &mut xs.* }() => …); g`) is such a holder, and so is the hidden result of a function with an
`ensures`.

- `local_borrow_result_borrow_of` (`src/evaluator/utils.yo`) no longer treats a place rooted at a holder that `bind`
  registered as the borrow itself (`_lb_root_is_bound_holder`: a bound holder that is not a reference binding).
  Returning it is judged by `return_check`, as the same value written as the result is. A reference parameter's places
  forward, and a local's are E0912 ("Cannot return a value holding `xs`: the origin names a local of this function").
  A reference binding (`y := &x; y`) is still "Cannot return the local borrow `y`".
- A typed declaration whose declared type hides the value's type binds the value's origin
  (`src/evaluator/exprs/assignment.yo`: an opaque `Impl(...)` declared type, `is_opaque_impl_type`, or a value whose
  own type carries an origin). The checked exit's `(__yo_contract_ret_K : Impl(Iterator(...))) = body` is one. Before,
  its holder had no entries, so the return rule read the hidden local's own place and rejected it.

Tests: `tests/local-borrows.test.yo` ("a holder of a parameter's lend is returned by its name", and the E0912 for a
local's lend), `tests/generators.test.yo` ("a local generator that borrows a parameter is returned (G7)", bound and
under an `ensures`).
