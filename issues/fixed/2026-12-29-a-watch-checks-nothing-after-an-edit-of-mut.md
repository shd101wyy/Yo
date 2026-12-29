# `yo check --watch` checks nothing after an edit of `mut`

**Severity:** S2

**Fixed** in v0.2.97 (`_tree_shows_every_edit`, `src/module-manager.yo`). New in v0.2.96: v0.2.95 checked the file again.

## Reproducer

`tests/cli-cases/check-watch-once-sees-mut`. Under `yo check m.yo --watch`, change `mut(x) := n;` to `x := n;`:

```yo
main :: (fn() -> unit)({
  n := i32(1);
  mut(x) := n;
  x = i32(2);
  _ := x;
});
export(main);
```

```
watch: revalidated 0 definition(s), rechecked 0 file(s), 0 failed (0ms)
```

`yo check` refuses the new text with E0917.

## Root cause

A round compares the definitions of the old and the new text by a hash of their trees and evaluates the ones that differ. `mut` is not in the tree: `desugar_if_calls` takes it off and notes where the binding stands. So the two texts had the same definitions. `thread_local(x)`, and an `unsafe(…)` taken off around an `impl` or a lent place, are noted the same way.

The comparison is older than v0.2.96, but v0.2.95 looked an entry file up under a name it was not stored under, and then checked the whole file. Files that another file imports had the fault before.

## Fix

A round also compares the tokens, statement by statement, without white space and comments. When more statements differ in their tokens than definitions differ in their trees, it checks the whole file and its importers. An edit of comments or layout still checks nothing.

A binding without `mut` at the very position where one with `mut` stood is [another fault](../2026-12-29-a-watch-takes-new-code-for-the-code-that-stood-in-its-place.md), still open.
