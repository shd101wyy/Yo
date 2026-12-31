# `for(&xs(i), x => ...)` over an element that is itself a collection is a false E0901

**Severity:** S2 — a valid program is rejected: the loop only lends the element, and the error says that it cannot be
copied. Nothing is unsound. `for(xs(i).iter(), x => ...)` is accepted and walks the same elements.

- Filed: 2026-12-25 (met in `src/verifier/lean/simplex.yo`, PROOF_KERNEL KS).
- Status: open. The v0.2.93 seed and develop at `fb1a5a9786` have the same code.

## Reproducer

```yo
{ String } :: import("std/string");
{ ArrayList } :: import("std/collections/array-list");
main :: (fn(io : Io) -> unit)({
  mut(rows) := ArrayList(ArrayList(String)).new();
  rows.push(ArrayList(String).new());
  (mut(n) : usize) = usize(0);
  for(&rows(usize(0)), t => {
    n = (n + t.len());
  });
});
export(main);
```

```text
error[E0901]: use of moved value: cannot copy `rows(usize(0))`, whose type `ArrayList(String)` is move-only, and it cannot be moved either: it is borrowed from the value that holds it (an element, or a binding into another value).
```

`for(&rows.index(usize(0)).*, ...)` and `for(rows.index(usize(0)), ...)` are rejected in the same way.

## Root cause

`src/expr.yo` lowers `for(&coll, x => ...)` to `(&coll).into_iter()` when `_fd_source_is_place(&coll)` holds, and
otherwise binds the source first: `mut(for_src) := coll`. The test is syntactic and is made before evaluation, where an
indexed element `rows(i)` has the form of a call. So the element is bound by value, which is the copy that E0901 refuses.
std's collections with a borrowed walk are all move-only (`Array(T, N)` has none, E0610), so for them it is always this
error. A `Copy` type of a program with its own `IntoIterator` for `&mut C` would be walked as a copy, and
`for(&mut rows(i), ...)` would write to the copy; that was not run.

The fix has to decide after evaluation whether the source is a place (an index that is `&self -> &T`), or lend a call's
result without binding it by value.

Related: `2026-12-23-a-borrowed-match-of-an-array-element-or-of-a-ranges-element-is-a-false-e0901.md`, the same false
error at a `match` scrutinee.
