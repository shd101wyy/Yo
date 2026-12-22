# An argument lent through a call is not checked against the other arguments

**Severity:** S1 — a safe program passes `yo check` and reads freed heap memory: a call lends an element of a list as `&Self` and lends the whole list as `&mut` through a helper's result, and nothing reports the overlap.

- Filed: 2026-12-22. Found by the Fable consult on receivers at a reference type (probe `al`), then widened by the v0.2.92 coordinator to a receiver that owns memory.
- Affects: v0.2.90 and v0.2.91, both run.
- Status: open; lane `v0292/arg-exclusive-calls`.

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

Not traced. The exclusivity check sees a place spelled in the argument and does not see the origin of a call's `&mut` result.

## Fix

Check the origin of every argument's value, a call result's included, against the other arguments' borrows. The tests cover a receiver and a plain first argument, a field and an element, and a generic instantiation, with positive programs beside them.
