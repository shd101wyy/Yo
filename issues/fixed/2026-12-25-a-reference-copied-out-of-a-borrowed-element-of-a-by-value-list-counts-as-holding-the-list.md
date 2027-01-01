# A reference copied out of a borrowed element of a by-value list counts as holding the list

**Severity:** S2: a valid program that v0.2.93 accepts is refused.

- Filed: 2026-12-25, found while checking the known issues of v0.2.94 on ca5ff5db39.
- Status: fixed in v0.2.100.

## Reproducers

A loop over a borrow of the list:

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
f :: (fn(generic(p : Origin), t : &mut Option(&(i32, p)), v : ArrayList(&(i32, p))) -> unit)({
  for(&v, e => {
    t.* = .Some(e.*);
  });
});
main :: (fn() -> unit)({
  n := i32(7);
  mut(o) := Option(&i32).None;
  mut(l) := ArrayList(&i32).new();
  l.push(&n);
  f(&mut o, l);
  match(o, .Some(r) => println(r), .None => ());
});
export(main);
```

```text
error[E0912]: Cannot store a reference to the local `v` through `t`: `t`'s pointee belongs to the caller and outlives this call, while the origin names a local of this function, whose storage ends with the body.
  --> main.yo:5:11
  |
5 |     t.* = .Some(e.*);
  |           ^
help: store an owned value instead, or a reference the caller passed in
help: run `yo explain E0912` for more information
```

The same function with `copied()` has the same error, at `.copied()`:

```yo
{ ArrayList } :: import("std/collections/array-list");
f :: (fn(generic(p : Origin), t : &mut Option(&(i32, p)), v : ArrayList(&(i32, p))) -> unit)({
  t.* = v.iter().next().copied();
});
```

Expected: both are accepted. What is stored is a `&(i32, p)` that the list held, a copy of the caller's reference and no place in `v`.

## What is accepted

`for(v, e => { t.* = .Some(e); })`, `t.* = .Some(v(usize(0)))`, and `v(i)` in a `while`. Each was run under AddressSanitizer.

## Where it comes from

`yo check` on compilers that were at hand:

| Compiler | The loop | `iter().next().copied()` |
| --- | --- | --- |
| v0.2.93 | accepted | accepted |
| three lane builds with #2723 and without #2731, #2732 and #2734 (d4958cb839, fa9f57bd70, 87ca28211d) | E0912 | E0911 |
| 996e1a06e8 | E0912 | E0912 |
| ca5ff5db39 | E0912 | E0912 |

Between v0.2.93 and #2723 develop has no change of the compiler.

## Root cause

Not traced. The item of a borrowed loop is a `&(&(i32, p), v)`, and the error names `v`: the copy `e.*` is judged by the place the outer reference points into, and not by the origin that the inner one spells. The neighbour is `issues/fixed/2026-12-24-what-a-local-list-over-a-spelled-origin-gives-back-counts-as-holding-the-list.md`, whose programs are accepted again at ca5ff5db39 while these are not.

## Test

Both programs as `// expect: accept` rows of `tests/origins/unsound/`, each with a twin that stores a reference to a local of `f` (E0912).

## Fix

Fixed in v0.2.100. The refusal was the tree borrow checker's, which is deleted; the loan-facts pass accepts the program, and it runs clean under the address sanitizer.

Test: `tests/origins/accepted/a-reference-copied-out-of-a-borrowed-element-of-a-by-value-list-counts-as-holding-the-list-1.yo`, `tests/origins/accepted/a-reference-copied-out-of-a-borrowed-element-of-a-by-value-list-counts-as-holding-the-list-2.yo` (`scripts/origins-unsound.sh`).
