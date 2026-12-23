# A copy of a holder read through a reference cannot be returned under its declared origin (E0923)

**Severity:** S2: a right program is refused.

- Filed: 2026-12-23, found beside `issues/fixed/2026-12-23-a-local-bound-to-a-members-self-result-is-typed-over-the-impls-own-origin.md`.
- Status: fixed in v0.2.93. In v0.2.92.

## Reproducer

`issues/repros/2026-12-23-a-copy-of-a-holder-read-through-a-reference-cannot-be-returned-under-its-declared-origin.yo`:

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

## Root cause

`_origin_of_into` (`src/evaluator/utils.yo`) gave the read `x.*` of a reference parameter the parameter's own place, `x`, as its root. That is right for a referent whose type leaves an origin out, where the parameter is the only name there is for what the referent holds. The type `H(q)` names everything the copy holds, and `x` is then a root the value does not have.

## Fix

`_param_copy_origin_names`: a copy read through a reference parameter whose type names every origin it holds is rooted at those origins. It is used where a value's roots are read (`_origin_of_into`) and where a by-value position asks which origins a value carries (`_byvalue_param_origin_names_into`). A `&mut` read through a reference reborrows and is no copy, and keeps the parameter as its root.

## Test

`tests/origins/unsound/copy-through-reference-*.yo`: three accept rows, and must-reject twins in which the copy goes to a slot over another origin or outlives what `q` names.
