# A shared reference receiver's `clone()` reads through to its referent's `clone`

**Severity:** S1. Valid programs fail to compile: `f.clone()` on `f : &F` at `F = &i32` is E0601, so
`tests/shape-forms.test.yo` (23 tests) failed to compile on the v0.2.90 integration chain, and `rr.clone()` on
`rr : &&T` bound a `T` where it binds the `&T` copy.

Found 2026-12-17 on the v0.2.90 integration chain (`integ/v0290`, tip `dc870a457`). The seed v0.2.89 and develop
`828cc2c7d` compile it; a stage 1 of chain row 6 (`v0290/s1-fieldread`, `a70663c6e`) is the first that fails.

## Reproducer

`issues/repros/2026-12-17-a-shared-reference-receivers-clone-reads-through-to-its-referents-clone.yo`:

```yo
{ assert } :: import("std/assert");
dup :: (fn(generic(F : Type), f : &F, where(F <: Clone)) -> F)(f.clone());

main :: (fn() -> unit)({
  n := i32(5);
  r := &n;
  x := dup(&r);
  assert(x.* == i32(5), "a bound's clone at F = &i32");
});
export(main);
```

```text
error[E0601]: Cannot unify incompatible types: "i32" and "&i32"
  --> tmp/fixme.yo:2:65
  |
2 | dup :: (fn(generic(F : Type), f : &F, where(F <: Clone)) -> F)(f.clone());
  |                                                                 ^
help: run `yo explain E0601` for more information

note: in `dup` with F = &i32, instantiated here
  --> tmp/fixme.yo:7:8
  |
7 |   x := dup(&r);
  |        ^^^
```

The non-generic form, with a `Clone` referent: `pp.clone()` on `pp : &&_Foo` (`derive(_Foo, Clone)`) binds a
`_Foo`, so `q.*.n` is E0621 ("`q` has type `_Foo`, a value"); develop binds the `&_Foo` copy. With a referent that
is not `Clone` (`tests/ref-of-ref.test.yo`'s `_RrFoo`) the result stayed the `&_Foo`, which is why row 6's own tests
did not see it.

## Root cause

`rr.clone()` on a receiver whose value is a shared reference `&U` (a `&&U` binding read through once, or `f : &F` at
`F = &U`) finds no impl: no impl declares a `clone` for `&U`. The miss is answered by `_try_structural_copy_clone`
(`src/evaluator/calls/function.yo`): every `&U` is `Copy`, so its clone is the copy, as Rust's
`<&T as Clone>::clone` is (#2474, F1 of VERDICTS-116).

Before that fallback runs, R-PROBE's deref step (`_find_receiver_method_of`) retries a reference-valued receiver
read through, `rr.*.clone()`. On develop the synthesized `rr.*` on an atom receiver did not evaluate, so the step
found nothing and the miss reached the copy. Row 6 made the `.*` arm for a place whose type is a reference take a
synthesized star on an object of any shape (`src/evaluator/exprs/property-access.yo`), which its field
read-through needs (`pp.n` on `pp : & &T`). The deref step's `rr.*` now evaluates to `U`, and the retry finds `U`'s
own `clone` (`i32`'s, `_Foo`'s), whose result is `U`, not `&U`.

## Fix

The deref step skips a shared reference value's `clone()` (`recv_clones_itself`, `_find_receiver_method_of`): that
call is the reference's own, the copy, and the miss stays `_try_structural_copy_clone`'s. `_is_shared_reference_type`
is the one test both read. Every other method a reference lacks still reads through it, so row 6's behaviour holds:
`pp.n` and `pp.get()` on `pp : & &T` read the referent's member. A `&mut U` is not `Copy`, and its `clone()` still
reaches `U`'s.

## Test

`tests/ref-of-ref.test.yo`, "a & &T receiver's clone is the &T copy, not the referent's clone": `pp.clone()` with a
`Clone` referent, `rr.clone()` on a `&&i32`, a `Clone` bound's clone at `F = &i32` and `F = &_RrCl`, and
`pp.get()` reading through. On row 6's stage 1 the file fails to compile (E0621 at `q.*.n`, 0 of 15 ran). With the
fix, it and `tests/shape-forms.test.yo`'s "a Clone bound that admits a reference type clones it as the copy" pass.
