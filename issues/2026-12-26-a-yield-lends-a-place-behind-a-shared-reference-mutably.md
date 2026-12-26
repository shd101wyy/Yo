# `yield(&mut place)` lends a place that is only behind a `&`

**Severity:** S1: safe code writes through a shared reference, and `yo check` accepts it. The caller's binding is not `mut`.

Found on 2026-12-26 by lane loans-solve, while reading why the loans pass accepts a generator that hands out one
element twice. The released v0.2.93 accepts it.

## Reproducer

`tests/origins/unsound/yield-mut-of-a-shared-field.yo`:

```yo
{ println } :: import("std/fmt");
P :: struct(a : i32);
each :: (fn(p : &P) -> Impl(Iterator(Item := &mut i32)))(
  gen({ p }() => {
    yield(&mut p.a);
  })
);
main :: (fn() -> unit)({
  p := P(a : i32(1));
  for(each(&p), x => {
    x.* = i32(7);
  });
  println(&p.a);
});
export(main);
```

It prints `7`. So do `yield-mut-of-a-shared-lists-element.yo` (`yield(&mut xs(usize(0)))` with
`xs : &ArrayList(i32)`) and `yield-mut-through-a-shared-reference.yo` (`yield(&mut p.*)` with `p : &i32`).
`yield-mut-of-a-mutable-place-pos.yo` has the three places through a `&mut` capture.

## Root cause

`evaluate_yield` (`src/evaluator/builtins/gen.yo`) strips the marker, evaluates the place as one that is read, and
builds the item's type with `&mut`. It never asks whether the place may be written, as a `&mut` argument, a
`y := &mut place` and a store into a reference field do.

The same omission leaves an element access on `index` where `xs` is a `&mut`: `yield(&mut xs(i))` calls
`index(self : &Self)`, not `index_mut`, and the emitted C writes through the shared result. A list holds two loans of
kind `&` for two such yields, so the loans pass sees no conflict when a generator hands out one element twice
(`tests/origins/facts/review/gen-item-same-element-twice.yo`).

## Fix

`_require_writable_place`: the checks a `y := &mut place` makes, and the promotion of its element accesses to
`index_mut`.
