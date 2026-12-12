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
(`src/evaluator/trait-checking.yo`), and no impl declares a `clone` member for a reference type. A reference
binding's receiver read goes through one reference (the read rule), so `rr.clone()` on a `&&i32`, and `f.clone()`
on `f : &F` at `F = &i32`, have the receiver type `&i32`. R-PROBE finds no slot for it, because `i32`'s `clone` has
the slot `&i32` and the receiver IS a `&i32`. So the lookup misses. On a miss,
`_try_structural_copy_clone` (`src/evaluator/calls/function.yo`) lowers `.clone()` on a structurally `Copy`
receiver to the receiver itself, and on a `&str` view as well. It returned early for a reference receiver:
`copy_structural_parts` has no case for `Reference`.

## Fix

`_try_structural_copy_clone` also takes a receiver whose type is a shared reference `&U`. Like every `&T` it is
`Copy`, and its clone is the copy, as Rust's `<&T as Clone>::clone` is: the call lowers to the receiver, typed
`&U`. It runs only after the lookup missed, so `r.clone()` on an `&i32` still calls `i32`'s `clone`. A `&mut T` is
not `Copy` and is not affected.

## Test

`tests/shape-forms.test.yo`, "a Clone bound that admits a reference type clones it as the copy":
- `Type.map_fields(self, (), clone_field)` over `_SRef :: struct(at : &i32, lo : usize)`, compared with
  `derive(_DRef, Clone)`;
- the reproducer's `dup(&r)`;
- `rr.clone()` on a `&&i32`.

The batch fails to compile before the fix (E0610) and passes after it.
