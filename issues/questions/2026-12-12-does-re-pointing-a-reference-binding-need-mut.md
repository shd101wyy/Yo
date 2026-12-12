# Does re-pointing a reference binding need `mut(name)`?

**Status:** OPEN question, found 2026-12-12 by the v0.2.89 lane `p1b` on develop `73b10808a`.

## The question

Decision 47 says every binding is immutable unless its name is wrapped in `mut(...)`, and that the marker gates
reassignment (`x = v`, `plans/reference/VALUES_AND_OWNERSHIP.md` §3). §4 says a re-point applies to "a `mut(cur)`
reference binding". The compiler re-points an unmarked one:

```yo
{ println } :: import("std/fmt");
main :: (fn() -> unit)({
  x := i64(1);
  y := i64(2);
  r := &x;
  r = &y;
  println(`${r.*}`);
});
export(main);
```

`yo check` accepts it on 0.2.87. It accepts `s := &y; r = s;` the same way, and, since P1b-1a, `r = f(&y)`. The user manual's
cursor walk (`docs/en-US/OWNERSHIP_AND_BORROWING.md`, "Re-pointing") re-points `cur := &mut list.head` without
`mut(cur)`. The exemption is in `binding_require_mut` (`src/evaluator/utils.yo`): "A borrow is written THROUGH, not
written", which is right for `r.* = v` and does not separate the re-point, which writes the binding itself.

## Options

1. A re-point needs `mut(r)`, as every other reassignment does (Rust: `let mut cur = &mut list.head;`). E0917 on an
   unmarked re-point; the manual's examples, std, `src/` and the tests that re-point gain `mut(...)`.
2. A reference binding is re-pointable without a marker; §4's "a `mut(cur)` reference binding" is corrected.

## Recommendation

Option 1. It is the explicit spelling (the binding changes, so its declaration says so), it is decision 47's rule
with no exception, and the re-point already reads as a reassignment in both the plan and R-ASSIGN. The cost is a
sweep of re-pointing sites, found by the E0917 itself.
