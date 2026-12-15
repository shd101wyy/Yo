# A `Clone` bound admits a reference type, and the bound's `clone()` call on it is E0610

**Severity:** S2. A correct generic is rejected at one of its instantiations. `where(F <: Clone)`
accepts `F = &i32`, because `&T` is `Copy`. Then `f.clone()` in the bounded body is E0610 at that
instantiation, "No method "clone" on &i32". So either `&T` is not `Clone` and the bound should reject it,
or it is `Clone` and the method lookup misses its `clone`. Outside a generic, `rr.clone()` on a `&&i32`
is the same E0610.

Found 2026-12-12 by Fable 5.2's VERDICTS-116 probes (`p3e`, `p3f`), filed by the v0.2.89 lane `rf1b`.
It blocks `Type.map_fields(self, (), clone_field)` over a struct with a `&T` field, which
`derive(P, Clone)` accepts: the builtin special-cases reference fields, and a shape form does not
(VERDICTS-116 §2). It reproduces with the v0.2.87 seed and with a develop build at `6cb0c906f`.

## Reproducer

`issues/repros/2026-12-12-a-clone-bound-admits-a-reference-type-whose-clone-call-is-e0610.yo`:

```yo
dup :: (fn(generic(F : Type), f : &F, where(F <: Clone)) -> F)(f.clone());
main :: (fn() -> unit)({
  n := i32(1);
  r := &n;
  x := dup(&r);
  _ := x;
});
export(main);
```

```text
error[E0610]: No method "clone" on &i32: the type has no field or method with that name.
Receiver slot types probed: &&i32, &&&i32, &mut &&i32, &i32, &mut &i32.
  --> p3e-ref-clone-min.yo:3:65
  |
3 | dup :: (fn(generic(F : Type), f : &F, where(F <: Clone)) -> F)(f.clone());
  |                                                                 ^
note: in `dup` with F = &i32, instantiated here
```

## Root cause

`&T` is `Clone` (and `Copy`). `type_implements_trait` answers so structurally
(`src/evaluator/trait-checking.yo`), and no impl declares a `clone` member for a reference type.

The lookup misses because of where R-PROBE looks (`src/evaluator/calls/function.yo`). Its candidates are the
methods registered on the receiver's PLACE type, and on that type's `&` and `&mut`. A reference binding's read
goes through the binding's own reference, so for `rr : &&i32`, and for `f : &F` at `F = &i32`, the place is
`&i32` (`_receiver_own_reference_type`). The candidates are therefore the methods registered on `&i32`, `&&i32`
and `&mut &i32`, and no impl registers any. The five "probed" slots in the message are the ranks those candidates
would take. The `&i32` in that list is the by-value slot of a method registered on `&i32` itself. It is not the
`self : &Self` slot of `i32`'s `clone`, which is registered on `i32`, one read-through further. Only the deref step
reaches `i32`'s methods, and a bare `rr.m()` on a `&&T` binding does not resolve through it (FUNCTIONS.md: "a bare
`rr.m()` on a `&&T` binding is not resolved"; measured: `rr.clone()` is E0610 on the RF-1b stage 1). A written `rr.*.clone()` does take that step and calls `i32`'s `clone`: it
compiles on the same binary and gives an `i32`. So nothing answers `rr.clone()`.

On a miss, `_try_structural_copy_clone` (`src/evaluator/calls/function.yo`) lowers `.clone()` on a structurally
`Copy` receiver to the receiver itself, and on a `&str` view as well. It returned early for a reference receiver,
because `copy_structural_parts` has no case for `Reference`.

## Fix

`_try_structural_copy_clone` also takes a receiver whose type is a shared reference `&U`. Like every `&T` it is
`Copy`, and its clone is the copy, as Rust's `<&T as Clone>::clone` is: the call lowers to the receiver, typed
`&U`. It runs only after the lookup missed, so `r.clone()` on an `&i32` still calls `i32`'s `clone`. A `&mut T` is
not `Copy` and is not affected.

Re-checked 2026-12-14 on the `rf1bfix` stage 1 (`d375467cb`): `&&i32`, `&&String` and `&&_Foo` (a struct with a
written `Clone`) receivers all resolve the same way, each `rr.clone()` to the `&T` that `rr` refers to (a typed
binding `(b : String) = qq.clone()` is E0601). That is Rust's `<&T as Clone>::clone`. `rr.*.clone()` still clones
the referent. One pre-existing defect shows on that `&T` value: bound by `:=`, `c := pp.clone()`, a field read
`c.n` is an evaluator internal error. `c := pp.*` gives the same error on the v0.2.88 seed, so it is not this fix's.
It is filed as `issues/fixed/2026-12-14-a-field-read-through-a-reference-value-bound-by-value-is-an-internal-error.md`.

## Test

`tests/shape-forms.test.yo`, "a Clone bound that admits a reference type clones it as the copy":
- `Type.map_fields(self, (), clone_field)` over `_SRef :: struct(at : &i32, lo : usize)`, compared with
  `derive(_DRef, Clone)`;
- the reproducer's `dup(&r)`;
- `rr.clone()` on a `&&i32`.

The batch fails to compile before the fix (E0610) and passes after it.
