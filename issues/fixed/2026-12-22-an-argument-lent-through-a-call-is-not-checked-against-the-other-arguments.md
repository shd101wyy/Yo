# An argument lent through a call is not checked against the other arguments

**Severity:** S1 — a safe program passes `yo check` and reads freed heap memory: a call lends an element of a list as `&Self` and lends the whole list as `&mut` through a helper's result, and nothing reports the overlap.

- Filed: 2026-12-22. Found by the Fable consult on receivers at a reference type (probe `al`), then widened by the v0.2.92 coordinator to a receiver that owns memory.
- Affects: v0.2.90 and v0.2.91, both run.
- Status: fixed in v0.2.92 (lane `v0292/arg-exclusive-calls`).

## Reproducer

```yo
{ System } :: import("std/heap/system");
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
global_allocator :: System;
Foo :: struct(s : ArrayList(i32));
impl(
  Foo,
  n : (fn(self : &Self, other : &mut ArrayList(Foo)) -> usize)({
    other.clear();
    other.push(Foo(s : ArrayList(i32).new()));
    usize(self.s(usize(0)))
  })
);
P :: struct(xs : ArrayList(Foo));
inner :: (fn(x : &mut P) -> &mut ArrayList(Foo))(&mut x.xs);
go :: (fn(x : &mut P) -> usize)(x.xs(usize(0)).n(inner(x)));
main :: (fn() -> unit)({
  mut(a) := ArrayList(i32).new();
  a.push(i32(41));
  mut(l) := ArrayList(Foo).new();
  l.push(Foo(s : a));
  mut(p) := P(xs : l);
  println(go(&mut p).to_string());
});
export(main);
```

`yo check` accepts it. Compiled with `--optimize 0 --sanitize address --cc clang` and run:

```text
ERROR: AddressSanitizer: heap-use-after-free
READ of size 4
```

The program uses `System` as its heap because AddressSanitizer does not see a use after free inside the default heap.

## What is right

The same overlap spelled in place, `x.xs(usize(0)).n(&mut x.xs)`, is E0910:

```text
error[E0910]: This argument lends `&mut` `x`, which an earlier argument of the same call lends to it (`(x.xs)(usize(0))`)
```

Decision 28 (`plans/reference/VALUES_AND_OWNERSHIP.md` §3) says that a `&mut` argument may not overlap any other argument, the receiver included, however the `&mut` was obtained.

A receiver of a small `Copy` type hides the bug: `&Self` is then passed by value, so the callee reads a snapshot. That program prints a stale value and touches no freed memory.

## Cause

The check of a call's earlier lends against its later arguments walks each later argument's AST
(`_find_lent_place_access` for a place an argument lends, `_find_value_loan_access` for a loan an argument's value
holds, both in `src/evaluator/calls/function.yo`). Both found a `&mut` lend by its spelling: a `&mut` node, or the
receiver of a `&mut self` method. Two lends have neither:

1. A `&mut` reference passed whole: `inner(x)`, `count(h.r)`, `.Some(x)`, `H(x)(r : x)`. The result's type is
   irrelevant: `x.xs(usize(0)).k(count(x))`, with `count` returning a `usize`, was accepted too.
2. `y := &mut place` in a block argument. The parser turns it into `__yo_mut(y) := place`, so no `&mut` node is left.

## Fix

Both walkers ask what a written argument does (`_is_bare_mut_lend`): it lends exclusively when it is a place at a
`&mut` parameter slot, or a `&mut` reference that the call's value carries on. `_mut_borrow_binding_place` reads the
place of a `&mut` binding or re-point. The bare and the marked spelling now get one verdict, so `f(x, count(x))` and
`x.xs.push(count(x))` are E0910 as `f(x, count(&mut x.*))` was. A helper `(fn(x : &mut P) -> &mut T)` lends all of `x`,
because its signature names no field.

The compiler had ten such calls, std none, and the tests eleven, all in the two corpus models. None was seen to free
memory. Twenty compute the argument first now; one compiler site passed a `&mut` to a function that only reads
(`_msp_param_index` takes a `&`).

Tests: `tests/origins/unsound/arg-excl-*.yo`, 18 programs that must be E0910 and one that must be accepted.
