# `f(&ArrayList(i32).new(), &mut ArrayList(bool).new())`: two temporaries built through one type name are taken for one place, a false E0910

**Severity:** S3 — a correct call is refused. The error names the type `ArrayList` as the place, and the workaround (bind
one of the two to a name) is one line.

- Filed: 2026-12-25, met in `src/evaluator/calls/function.yo` while adding an argument.
- Affects: the seed v0.2.93 (run). Status: fixed in v0.2.100.

## Reproducer

```yo
{ ArrayList } :: import("std/collections/array-list");
fill :: (fn(a : &ArrayList(i32), b : &mut ArrayList(bool)) -> usize)({
  b.push(true);
  a.len() + b.len()
});
main :: (fn() -> unit)({
  _n := fill(&ArrayList(i32).new(), &mut ArrayList(bool).new());
});
export(main);
```

```
error[E0910]: This argument lends `&mut` `ArrayList`, which an earlier argument of the same call lends to it (`&(ArrayList(i32).new())`)
```

## Root cause

Not traced to a line. The overlap test of a call's lends takes the root of `ArrayList(bool).new()` to be the name
`ArrayList`, which is a type: the call builds a new value, so the lend has a root of its own. A lend of a consuming call's
result has the same shape (`issues/fixed/2026-12-23-the-address-of-a-consuming-calls-result-is-a-false-e0910.md`).

## Fix shape

A lent operand whose root names a type, or that is a call returning a value, is a temporary: no other argument can reach it.

## Fix

Fixed in v0.2.100: the rule was the tree borrow checker's, which is deleted. The loan-facts pass reads the lowered body, where each temporary is a local of its own.

Test: `tests/local-borrows.test.yo`, "two temporaries of one generic type in one call".
