# An annotated reference binding of a projection call is E0901

**Severity:** S2. A correct program is rejected: `(t : &mut _S) = bump(h)` is E0901, while the unannotated
`t := bump(h)` binds the same reference.

Found 2026-12-13 by the v0.2.89 lane `rf1b` (`armref`), while narrowing why a generic projection call in a later
`match` arm failed (that arm is evaluated with the earlier arms' reference type as its expected type). It
reproduces on the `rf1bfix` build (`5e41b5ecb`) and on `armref`.

## Reproducer

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
_S :: struct(n : i32);
bump :: (fn(s : &mut _S) -> &mut _S)({
  s.n = (s.n + i32(1));
  s
});
f :: (fn(h : &mut _S) -> unit)({
  (t : &mut _S) = bump(h);
  t.n = i32(9);
});
main :: (fn() -> unit)({
  mut(s) := _S(n : i32(0));
  f(&mut s);
  assert(s.n == i32(9), "written through t");
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `bump(h)`, whose type `&mut _S` is move-only, and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
```

A generic callee (`idm :: (fn(generic(T : Type), x : &mut T) -> &mut T)(x)`) gives the same error.

## Root cause (partial)

The annotation is the initializer's expected type, a reference. Under it the read rule (decision 43 step 2
N1e-2b, `_projection_result_as_reference`) types the call as the reference it returns, `&mut _S`. The call's
result temporary was attached at the pointee's type, which carries no origin, so it is not an owning temporary.
The annotated `:=`/`=` path is not the projection binding (`_bind_projection_result`): it transfers the value,
`transfer_explicit_copy_value` sees a non-owning `&mut` temporary, and that is E0901. The unannotated form takes
`_bind_projection_result` (`projection_call_mode_of`), which binds the reference.

## The bare-binding and chain shapes (2026-12-14)

Found while settling the second reader's Q3 on `v0289/armref`; develop (seed `yo 0.2.88`) gives the same results.

- **A bare `&mut` binding** is E0911 at its own declaration, although the manual says it moves
  (`docs/en-US/OWNERSHIP_AND_BORROWING.md`: "after `a := m` (or `(a : &mut T) = m`) …"):

  ```yo
  f :: (fn(m1 : &mut i32) -> unit)({
    (a : &mut i32) = m1;
    a.* = i32(1);
  });
  main :: (fn() -> unit)({
    mut(x) := i32(0);
    f(&mut x);
  });
  export(main);
  ```

  ```text
  error[E0911]: Cannot move `m1` here: `a` borrows `m1` with `&mut` and is still live, and a `&mut` borrow is exclusive: while it is live, `m1`, the places inside it and the places containing it are reached only through `a`.
    --> q3c.yo:2:20
  ```

  `evaluate_assignment` (`src/evaluator/exprs/assignment.yo`) first `bind`s `a` as borrowing what `m1` holds (N2b's
  binding freeze, a reborrow), then `transfer_value_into` moves `m1`: an access of `m1` while `a`'s fresh borrow is
  live.
- **A result chain** (`(a : &mut i32) = cond(c => m1, true => m2)`) is accepted as a reborrow: `bind` freezes both
  leaves until `a`'s last use (a write of `m1` or `m2` meanwhile is E0911) and neither moves, where `a := cond(...)`
  moves both. Sound, but not the manual's rule. (Its C did not compile:
  `issues/fixed/2026-12-14-a-typed-reference-declaration-of-a-result-chain-emits-the-leaves-as-values.md`.)

- **A field through the declared reference** fails to evaluate: after `(a : &mut S) = cond(c => m1, true => m2)` or
  `(a : &mut S) = { m1 }`, `a.n = i32(1)` is `error: Failed to evaluate left-hand side of assignment: (a.n)` and
  `_x := a.n` is `error: Failed to evaluate, got (a.n)`; `a.*.n` works. The declared `a` is a variable of type
  `&mut S`, not a reference binding, so the field read does not go through the reference. And
  `(a : &S) = cond(c => m1, true => m2)` over `&mut S` leaves is E0601 (no `&mut` to `&` at the arms).

## Fix direction

An annotated binding whose initializer is a projection call, a bare reference binding or a chain of
references, binds the reference as the unannotated one does (`_bind_projection_result`), moving a `&mut` binding
leaf as the manual states; `tests/origins/reference-read-rule.test.yo`'s `_rr_typed_chain` then stops using `m1`
after the declaration. It checks the annotation against the reference type, and the annotation's origin, if
it spells one, against the call's roots.

## Test

To add with the fix: the reproducer, and its generic-callee variant, as run tests in
`tests/origins/reference-read-rule.test.yo`.

## Fix

An annotated binding `(t : &U) = e` / `(t : &mut U) = e` in a body binds the reference `e` is, as `t := e` does
(`evaluate_annotated_reference_binding`, `src/evaluator/exprs/initialization-assignment.yo`, dispatched for `=` by
`is_annotated_reference_binding_candidate`). The annotation is evaluated first; when it is a reference type and `e` is a
reference expression, `e` is evaluated under it, as the typed declaration evaluates it (so a generic projection binds
its binders from the expected pointee), with R-TAIL's leaves registered as `:=` registers them, and the `=` node is
lowered to `t := e`, bound by `_bind_projection_result`:

- a projection call (`bump(h)`, `idm(h)`): the call is read as the reference it returns under the annotation, so its
  place is that reference's pointee (`_bind_projection_result`'s `place_type`, `is_reference_read`); `t` borrows the
  call's roots, and a later use of `h` while `t` lives is E0911;
- a bare reference binding (`m1`) and a result chain (`cond(c => m1, true => m2)`, `{ m }`): a `&mut` leaf moves into
  `t`, as the manual states (`OWNERSHIP_AND_BORROWING.md`, VERDICTS-76 Q1), so a later use of `m1` is E0901; the
  parameter case no longer fails at its own declaration;
- `t` is a reference binding, so `t.n` reads and writes through it.

The annotation is checked: its mode must be the reference's and its pointee the place's type, else the declaration
keeps the typed path and its diagnostics (`(a : &i32) = m` over `&mut i32` stays E0601, VERDICTS-76 Q1 row 6); an
origin it spells is the binding's declared origin, checked against the roots (`_annotation_declared_origin`, E0923 for
`static`). The binding's live range is the written statement's look-ahead (`local_borrow_alias_statement`).

Tests: "An annotated reference binding binds the reference", `_rr_typed_chain_moves` (E0901) and
`_rr_typed_call_freezes` (E0911) in `tests/origins/reference-read-rule.test.yo`; `_rr_typed_chain` no longer uses
`m1` after the declaration.
