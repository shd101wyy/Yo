# An impl for one value argument answers for another

**Severity:** S1: the wrong impl's member runs without a diagnostic.

- Filed: 2026-12-26 by lane impl-resolution. Seen on a compiler of `develop` 65cefd10ab.

## Reproducer

```yo
{ println } :: import("std/fmt");
Un :: trait(un : (fn(self : &Self) -> i32));
G :: (fn(comptime(T) : Type, comptime(N) : usize) -> comptime(Type))(struct(a : Array(T, N)));
impl(generic(T : Type), G(T, usize(3)), Un(un : (fn(self : &Self) -> i32)(i32(1))));
main :: (fn() -> unit)({
  g := G(i32, usize(4))(a : [i32(1), i32(1), i32(1), i32(1)]);
  println(g.un());
});
export(main);
```

This printed 1. `G(i32, usize(4))` has no `impl` of `Un`.

## Root cause

`try_match_generic_impl` (`src/evaluator/values/impl.yo`) matches the receiver `G(T, usize(3))` by synthesis, which binds type arguments. A value argument is recorded in the type as `unit`, so `3` and `4` were not compared. Two such impls for `3` and `4` were refused as duplicates before (`2026-12-25-generic-impls-for-two-values-of-a-type-constructors-argument-are-refused.md`), so accepting both without this fix would have run the first for each.

## Fix

A receiver written with a value argument covers a type only when the two instances were made with the same values, at any depth of the receiver (`header_values_exclude`, `src/evaluator/values/impl-header.yo`). The values are the ones that the constructor's instance records (`nominal_value_args`, from [the fix of two instances over different values](2026-12-26-two-instances-over-different-values-are-one-type-argument.md)), so one that no field uses is compared too. The call above is E0610 now.

Test: `tests/impl-overlap.test.yo`, "the receivers differ in a value argument" and "the receivers differ in a value argument that no field uses".
