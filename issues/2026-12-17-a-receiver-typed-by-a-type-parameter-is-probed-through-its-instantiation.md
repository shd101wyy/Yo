# A receiver typed by a type parameter is probed through its instantiation

**Severity:** S1 — a valid generic function calls the wrong impl with no diagnostic (`r6`: a `where(F <: Rd)` body whose `v.rd()` runs `Foo`'s `rd` at `F = &Foo`, where the bound's impl is `&Foo`'s), and another valid generic function fails to compile at one instantiation (`q2d`: E0601 in `dupv` with `F = &Foo`).

- Filed: 2026-12-17, from the Q2 ruling of `plans/verdicts/VERDICTS-122.md` ("Bug found"), measured on a tree-built binary of `2849db18a` (develop).
- Fix slot: v0.2.92, rule 5 of VERDICTS-122 (`VERDICTS-122.type-parameter-is-not-read-through` in `plans/DECISIONS.tsv`). Open until then.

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

## Fix (VERDICTS-122, rule 5)

When the receiver's type is a `SomeT`, the candidates with `Self` equal to the parameter (the slots `F`, `&F`, `&mut F`) come first; only a miss reads through the resolution. This holds for every bound's method, not only `clone`.

## Regression tests (to land with the fix, v0.2.92)

Both fail today, so they are not in `tests/impl-ref.test.yo` yet (a failing test there fails the whole file, and `scripts/bootstrap/known-failing.tsv` lists whole files). The fix PR adds them to `tests/impl-ref.test.yo`:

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

Until the fix, the two reproducers above are the check.
