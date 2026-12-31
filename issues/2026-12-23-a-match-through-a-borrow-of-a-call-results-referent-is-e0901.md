# `match(&f(&e).*, …)` over a move-only referent is E0901

**Severity:** S2 — a valid program is rejected. Binding the reference first (`k := f(&e); match(&k.*, …)`) compiles.

**Found:** 2026-12-23, by lane `v0293/ref-value-move`. For a projection call, as below, it is in v0.2.92. For a call whose result is a reference value (`match(&o.unwrap().*, …)`), develop before `issues/fixed/2026-12-23-a-deref-of-a-reference-value-moves-the-referent-out-of-its-owner.md` accepted it and freed the payload twice; since that fix it is this E0901.

## Reproducer

```yo
{ String } :: import("std/string");
E1 :: enum(A(s : String), B);
idp :: (fn(s : &E1) -> &(E1, s))(s);
main :: (fn() -> unit)({
  e := E1.A(s : String.from("en"));
  n := match(&idp(&e).*, .A(s) => s.*.len(), .B => usize(0));
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `idp(&(e))`, whose type `E1` is move-only, and it cannot be moved either: it is the value a pointer or reference points to, and that storage still owns it (a dereference copies, it never moves).
```

## Root cause

`evaluate_match_expression` (`src/evaluator/exprs/match.yo`) evaluates a scrutinee in place only when `is_place_expression` holds, which wants a chain of field reads rooted at a run-time variable, or when it is a marked element access (`scr_is_marked_index_place`). `f(&e).*` is rooted at a call, so it takes the `begin` route, whose tail is an owning temp: the referent would be copied into it, although the `&` marker asks for a borrow.

## Fix direction

A marked scrutinee whose outermost form is a `.*` names a place whatever its operand is, so it can take the expression route, as the marked element access does. The arms then borrow through the place, and the loan on `e` has to be the call's origin; rows for a write to `e` inside an arm belong with it.
