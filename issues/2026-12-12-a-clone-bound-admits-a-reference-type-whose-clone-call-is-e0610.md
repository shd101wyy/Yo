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

Not located. The bound check and the method probe disagree about `&i32`. `type_implements_trait`
answers `Clone` for it through `Copy`, but no impl provides a `clone` member at the receiver slots the
probe tries.

## Test

When it is fixed: a case in `tests/shape-forms.test.yo`, a `map_fields` `Clone` over a struct with a
`&i32` field, plus the reproducer as a run test. Both fail before the fix.
