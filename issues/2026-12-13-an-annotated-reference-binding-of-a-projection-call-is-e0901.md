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

## Fix direction

An annotated binding whose initializer is a projection call, or a chain of references, binds the reference as
the unannotated one does. It checks the annotation against the reference type, and the annotation's origin, if
it spells one, against the call's roots.

## Test

To add with the fix: the reproducer, and its generic-callee variant, as run tests in
`tests/origins/reference-read-rule.test.yo`.
