# A copy of a holder read through a reference cannot be returned under its declared origin (E0923)

**Severity:** S2: a right program is refused.

- Filed: 2026-12-23, found beside `issues/fixed/2026-12-23-a-local-bound-to-a-members-self-result-is-typed-over-the-impls-own-origin.md`.
- Status: fixed in v0.2.100.

## Reproducer

`tests/origins/accepted/a-copy-of-a-holder-read-through-a-reference-cannot-be-returned-under-its-declared-origin.yo`:

```yo
same :: (fn(generic(q : Origin), x : &Option(&(i32, q))) -> Option(&(i32, q)))(x.*);
main :: (fn() -> unit)({
  a := i32(1);
  x := Option(&(i32, a)).Some(&a);
  w := same(&x);
  _ := w.is_some();
});
export(main);
```

```text
error[E0923]: Cannot return a value holding `x`: the result is declared `Option(&i32)`, whose origin does not name `x`, and a result points only into the places its origin lists.
```

`x.*` is an `Option(&(i32, q))`, a value: a copy holds what the option holds, `q`, and not the place `x` lends. A member `same : (fn(self : &Self) -> Self)(self.*)` on `Option(&(i32, q))` is refused with the same message. So is a declared holder that is `Copy`, `same : (fn(generic(q : Origin), x : &H(q)) -> H(q))(x.*)`; building it from its field, `H(q)(v : x.v)`, is accepted.

A reference cloned through a generic function meets it too. `dup : fn(generic(F : Type), f : &F, where(F <: Clone)) -> F` with the body `f.clone()` is E0923 in `S(p)(at : dup(&s.at), lo : s.lo)`, where `s.at` is a `&(i32, p)`; at a field `&i32` that names no origin the same call is accepted. This is why the copy of a struct with a reference field in `tests/shape-forms.test.yo` is a function over the elided form.

## Root cause

Not looked into. The copy is judged as a borrow of the place it was read from.

## Test

The reproducer as an accept row in `tests/origins/unsound/`.

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-copy-of-a-holder-read-through-a-reference-cannot-be-returned-under-its-declared-origin.yo` (`scripts/origins-unsound.sh`).
