# Rebinding a by-value closure parameter that holds a borrow is E0909

**Severity:** S3 — a correct program is rejected: `mut(g) := f;` of a by-value closure parameter is E0909 at an instantiation whose closure holds a `&` or `&mut` capture, and E0917's own help tells the author to write that line.

Filed 2026-12-22 by the `v93-p5` lane, on develop `0416648ea3` with the v0.2.91 compiler.

## Reproducer

```yo
{ println } :: import("std/fmt");
twice :: (fn(n : i32, f : Impl(FnMut(a : i32) -> unit)) -> unit)({
  mut(g) := f;
  g(n);
  g(n);
});
main :: (fn() -> unit)({
  mut(t) := i32(0);
  twice(i32(4), { &mut t }(x) => {
    t.* = (t.* + x);
  });
  println(`${t}`);
});
export(main);
```

```text
error[E0909]: `g` would outlive `t` (the capture `t : &mut t` at r.yo:9:24): `t` is dropped first, and the closure would point at freed storage.
```

- Without the rebind, `f(n)` is E0917 ("Cannot call the `FnMut(...)` closure `f`: it is a parameter, and a parameter is
  immutable"), whose help is `mut(f_m) := f;`. So a by-value `Impl(FnMut(...))` parameter cannot be called with a
  closure that borrows.
- A generic `f : F` with `F <: FnMut(...)` is called directly (no E0917) and works; its rebind is the same E0909.

## Likely cause

`g` lives in the callee's frame, which ends before the call returns to the caller that owns `t`. The declaration-order
check behind E0909 (the borrower must be declared after what it borrows) compares `g`'s scope with the capture's root as
if both were in one frame. A by-value parameter's captures outlive the callee's frame, as a `&T` parameter's place does.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/rebinding-a-by-value-closure-parameter-that-holds-a-borrow-is-e0909.yo` (`scripts/origins-unsound.sh`).
