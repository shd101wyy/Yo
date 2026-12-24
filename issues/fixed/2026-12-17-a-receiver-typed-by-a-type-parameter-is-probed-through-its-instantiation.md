# A receiver typed by a type parameter is probed through its instantiation

**Severity:** S1 — a valid generic function calls the wrong impl with no diagnostic (`r6`: a `where(F <: Rd)` body whose `v.rd()` runs `Foo`'s `rd` at `F = &Foo`, where the bound's impl is `&Foo`'s), and another valid generic function fails to compile at one instantiation (`q2d`: E0601 in `dupv` with `F = &Foo`).

- Filed: 2026-12-17, from the Q2 ruling of `plans/verdicts/VERDICTS-122.md` ("Bug found"), measured on a tree-built binary of `2849db18a` (develop).
- Fixed: v0.2.92 (branch `v0292/v122q2`), rule 5 of VERDICTS-122 (`VERDICTS-122.type-parameter-is-not-read-through` in `plans/DECISIONS.tsv`).

## Reproducer 1: `q2d` — the `clone` face, E0601 at `F = &Foo`

`tmp/fixme.yo`:

```yo
{ assert } :: import("std/assert");
Foo :: struct(n : i32);
derive(Foo, Clone);
dupv :: (fn(generic(F : Type), v : F, where(F <: Clone)) -> F)(v.clone());
main :: (fn() -> unit)({
  a := Foo(n : i32(1));
  c := &a;
  y := dupv(c);
  assert(y.*.n == i32(1), "y");
});
export(main);
```

`yo check tmp/fixme.yo`:

```text
error[E0601]: Cannot unify incompatible types: "Foo" and "&Foo"
  --> tmp/fixme.yo:4:65
  |
4 | dupv :: (fn(generic(F : Type), v : F, where(F <: Clone)) -> F)(v.clone());
  |                                                                 ^
help: run `yo explain E0601` for more information

note: in `dupv` with F = &Foo, instantiated here
  --> tmp/fixme.yo:8:8
  |
8 |   y := dupv(c);
  |        ^^^^
yo: error: check: 1 file(s) failed evaluator coverage
```

std is hit too (v0.2.91): `l.extend_from_slice(z.as_slice())` on an `ArrayList(&ArrayList(i32))` is the same E0601, inside `std/collections/array-list.yo`.

Expected: `dupv` is `F`'s own `clone` at every instantiation, so at `F = &Foo` it returns the `&Foo` (a copy of the reference) and the program checks. At `F = &NoCl` (a non-`Clone` referent) the same body already works, because nothing is found on the referent.

## Reproducer 2: `r6` — the same hole for every bound's method, silently wrong

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
Foo :: struct(n : i32);
derive(Foo, Clone);
Rd :: trait(rd : (fn(self : &Self) -> i32));
impl(Foo, Rd(rd : (fn(self : &Self) -> i32)(self.n)));
impl(&Foo, Rd(rd : (fn(self : &Self) -> i32)(i32(100))));
viag :: (fn(generic(F : Type), v : F, where(F <: Rd)) -> i32)(v.rd());
viar :: (fn(generic(F : Type), f : &F, where(F <: Rd)) -> i32)(f.rd());
main :: (fn() -> unit)({
  a := Foo(n : i32(1));
  c := &a;
  pp := &c;
  println(`c.rd() = ${c.rd().to_string()}`);
  println(`pp.rd() = ${pp.rd().to_string()}`);
  println(`viag(c) at F=&Foo = ${viag(c).to_string()}  (F's own impl says 100)`);
  println(`viar(&c) at F=&Foo = ${viar(&c).to_string()}  (F's own impl says 100)`);
  println(`viar(c) at F=Foo = ${viar(c).to_string()}  (F's own impl says 1)`);
});
export(main);
```

`yo compile tmp/fixme.yo -o tmp/fixme && ./tmp/fixme`:

```text
c.rd() = 1
pp.rd() = 100
viag(c) at F=&Foo = 1  (F's own impl says 100)
viar(&c) at F=&Foo = 100  (F's own impl says 100)
viar(c) at F=Foo = 1  (F's own impl says 1)
```

The bound says `F`'s impl; the body of `viag` runs `Foo`'s. The `f : &F` shape (`viar`) is right at both instantiations.

## Root cause

R-PROBE (`_find_receiver_method_of`, `src/evaluator/calls/function.yo`) ranks the receiver-slot candidates of the receiver's RESOLVED type. For `v : F` at `F = &Foo` the receiver is a `&Foo`, so `Foo`'s `&Self` method (`Foo.clone`, `impl(Foo, Rd)`'s `rd`) is the exact match at step 0, before `F`'s own method (`impl(&Foo, ...)`, whose slot is `&&Foo`) is ever a candidate. The type already carries what is needed: `TypeValueNode.SomeT` keeps the parameter's id, bounds and `resolution`.

## The rule (VERDICTS-122, rule 5)

When the receiver's type is a `SomeT`, the candidates with `Self` equal to the parameter (the slots `F`, `&F`, `&mut F`) come first; only a miss reads through the resolution. This holds for every bound's method, not only `clone`.

## The fix

`_find_receiver_method_of` (`src/evaluator/calls/function.yo`). The body's check with the parameters abstract records, per call site (the method name's position, which every clone of the body shares), how many references the receiver's own type has above a type parameter its signature declares (`g_type_parameter_receiver_depths`; `v : F` is 0, `f : &F` 1). A specialization sees the receiver concrete; it takes that many references off the receiver's own type to get `Self = F` (`_type_parameter_self`) and looks the method up on `F`'s instantiation first, restricted to the traits the bounds supplied it from. Only a miss keeps the ordinary probe, which reads through `F`. A `clone` on `F = &U` that no impl answers is `&U`'s own, the copy (`_clone_copies_the_reference`).

The same helper carries the other half of VERDICTS-122 Q2 (rule 2): a VALUE of type `&U` with `U` not a reference (a written `pp.*` with `pp : & &NoCl`) no longer falls back to copying the reference; its `clone` is `U`'s, E0610 when `U` is not `Clone` (the cli-case `check-a-clone-through-a-written-deref-to-a-type-that-is-not-clone-is-e0610`; the miss names `U`).

## Regression tests

In `tests/impl-ref.test.yo`: "a Clone bound's clone on a receiver typed F is F's own at F = &Foo (q2d)", "a bound's method on a receiver typed F is F's impl at F = &Foo (r6)", and "a by-value bound method on a receiver typed F is F's impl at F = Bv and F = &Bv" (a by-value `self : Self` on the reference impl ties with the owned impl's `&Self` for an owned receiver; at `F = Bv` the call is `F`'s impl). The reproducers above, as first filed:



```yo
_PtFoo :: struct(n : i32);
derive(_PtFoo, Clone);
_PtRd :: trait(rd : (fn(self : &Self) -> i32));
impl(_PtFoo, _PtRd(rd : (fn(self : &Self) -> i32)(self.n)));
impl(&_PtFoo, _PtRd(rd : (fn(self : &Self) -> i32)(i32(100))));
pt_dupv :: (fn(generic(F : Type), v : F, where(F <: Clone)) -> F)(v.clone());
pt_viag :: (fn(generic(F : Type), v : F, where(F <: _PtRd)) -> i32)(v.rd());
test("a Clone bound's clone on a receiver typed F is F's own at F = &Foo (q2d)", {
  a := _PtFoo(n : i32(1));
  c := &a;
  y := pt_dupv(c);
  assert(y.*.n == i32(1), "y is the &_PtFoo copy");
});
test("a bound's method on a receiver typed F is F's impl at F = &Foo (r6)", {
  a := _PtFoo(n : i32(1));
  c := &a;
  assert(pt_viag(c) == i32(100), "F = &_PtFoo runs impl(&_PtFoo, _PtRd)");
  assert(pt_viag(a.clone()) == i32(1), "F = _PtFoo runs impl(_PtFoo, _PtRd)");
});
```

