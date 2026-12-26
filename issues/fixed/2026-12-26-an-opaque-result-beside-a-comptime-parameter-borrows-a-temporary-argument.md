# An opaque result beside a `comptime` parameter borrows a temporary argument

**Severity:** S2: a valid program is refused with E0911.
**Status:** FIXED 2026-12-26 on `v0295/join3-opaque`
**Found:** 2026-12-26, by `tests/generic-recursive-suspendables.test.yo` on the join of `v0294/opaque-last` and
`v0295/recursive-generic-gen`. A compiler of `develop` before that join refuses the reproducer too.

## Reproducer

```yo
Num :: trait(get : (fn(self : &Self) -> i32));
C :: struct(n : i32);
impl(C, Num(get : (fn(self : &Self) -> i32)(self.n)));
made_at :: (fn(comptime(U) : Type, n : i32) -> Impl(Num))(C(n : (n + i32(size_of(U)))));
sized_at :: (fn(comptime(V) : Type, n : i32) -> i32)({
  b := made_at(V, n - i32(1));
  b.get()
});
main :: (fn() -> unit)({
  n := sized_at(u16, i32(5));
  n;
});
export(main);
```

```text
error[E0911]: Cannot bind `b` to `made_at(V, n - i32(1))`: its value holds a reference into `n - i32(1)`, a temporary that ends with this statement, while `b` lives on.
```

`made_at(u16, n - i32(1))` compiled. A recursive call in a generator compiled too, until a call's result kept its opaque type
inside the function's own body.

## Root cause

An opaque result may borrow only where its signature lends (`note_declared_opaque_results`, `src/types/utils.yo`). The slot of
`comptime(U) : Type` is written without a mode, so it reads as a `&`, and the signature counted as one that lends.

## Fix

The `comptime` parameters are left out of the question. The other half, the argument that was taken for the borrowed one, is
`2026-12-26-a-borrow-is-kept-of-the-wrong-argument-beside-a-comptime-parameter-or-a-written-type-argument.md`.

Regression tests: `tests/opaque-generic-method.test.yo` and `_by_type` of `tests/generic-recursive-suspendables.test.yo`.
