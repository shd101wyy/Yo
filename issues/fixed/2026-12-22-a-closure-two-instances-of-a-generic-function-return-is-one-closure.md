# The closures two instances of a generic function return are one closure

**Severity:** S1 — a closure returned by a generic function runs another instance's body: a silent wrong answer in safe code.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
total :: (fn(generic(U : Type), t : U, xs : &ArrayList(usize)) -> usize)({
  mut(s) := usize(0);
  for(xs.iter().map(x => (x.* * size_of(U))), v => {
    s = (s + v);
  });
  s
});
main :: (fn() -> unit)({
  mut(xs) := ArrayList(usize).new();
  xs.push(usize(1));
  xs.push(usize(2));
  println(`${total(u8(1), &xs)} ${total(u64(1), &xs)}`);
});
export(main);
```

`3 24` is right; both calls compute with one instance's `U`. A closure a
generic function returns does the same:

```yo
{ println } :: import("std/fmt");
mk :: (fn(generic(U : Type), t : U) -> Impl(Fn() -> usize))(() => size_of(U));
ap :: (fn(f : &Impl(Fn() -> usize)) -> usize)(f());
main :: (fn() -> unit)({
  a := mk(u8(1));
  b := mk(u64(1));
  println(`${a()} ${b()} ${ap(&a)} ${ap(&b)}`);
});
export(main);
```

It prints `1 1 8 8`; `1 8 1 8` is right. A `comptime(U)` parameter prints
`8 8 8 8`. A closure with a capture list that holds no `U` does the same, and
so does an `Impl(FnMut() -> usize)` counter lent to an `&mut Impl(FnMut)`
parameter.

These siblings were right: a closure lent to a call inside the generic
function, an `io.async` body that reads `U`, a local function of the generic
function, and a method of a generic type whose parameter no field mentions.

## Root cause

A closure's type is its capture struct, and the struct's id is found by a key
of the literal's position, the closure's signature and its field types
(`cap_key`, `src/evaluator/utils/closure.yo`). Two specializations whose
closures differ only in a parameter the body reads have one key, so one capture
struct, and a call through the struct's id finds one closure for both.

It is the closure form of
[2026-12-22-two-instances-of-a-generic-generator-function-share-one-body.md](2026-12-22-two-instances-of-a-generic-generator-function-share-one-body.md):
the key has to name the function specialization too. A closure literal is
evaluated more than once per instance (the definition's trial, the
specialization, a re-evaluated clone), and all of those evaluations have to
find the same struct.

## Fix

The key also holds the id of the function specialization being evaluated
(`enclosing_instance`, `src/evaluator/context.yo`), the definition the
generator key uses. Every evaluation of one instance runs in that
specialization, so they find one struct; the definition's trial is no
specialization and has its own.

Tests: `tests/generic-closure-instances.test.yo`.
