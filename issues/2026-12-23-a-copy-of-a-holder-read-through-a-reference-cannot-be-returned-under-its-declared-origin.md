# A copy of a holder read through a reference cannot be returned under its declared origin (E0923)

**Severity:** S2: a right program is refused.

- Filed: 2026-12-23, found beside `issues/2026-12-23-a-local-bound-to-a-members-self-result-is-typed-over-the-impls-own-origin.md`.
- Status: open. Present in v0.2.92.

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

Not looked into. The copy is judged as a borrow of the place it was read from.

## Test

The reproducer as an accept row in `tests/origins/unsound/`.
