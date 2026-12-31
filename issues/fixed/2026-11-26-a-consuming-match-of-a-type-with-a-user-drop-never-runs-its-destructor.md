# A consuming `match` of a type with a user `Drop` never runs its destructor

**Severity:** S2 — `match(g, { name, n } => …)` on a value whose type implements `Drop` moves the fields into the arm and silently skips `drop` (a lock guard, a file wrapper or a counter's destructor never runs); Rust rejects the move (E0509).

**Status:** FIXED 2026-12-28 on `v0296/drop-and-names`

Found while implementing VERDICTS-76 Q2 (the Fable review's §7: "state what a consuming destructure does to a
type with a user `Drop` … the consuming match accepts it today"). The destructuring now rejects it
(E0901, "`G` implements `Drop`: moving its fields out would skip its destructor"); the consuming `match`
does not.

```yo
{ String } :: import("std/string");
{ println } :: import("std/fmt");
G :: struct(name : String, n : i32);
impl(G, Drop(drop : (fn(self : &mut Self) -> unit)(println("drop G"))));
main :: (fn() -> unit)({
  g := G(name : String.from("ann"), n : i32(7));
  s := match(g, { name, n } => name);
  println(&s);
});
export(main);
```

`yo check` accepts it, and the program (develop `77af20c87`, `--sanitize address --allocator system`)
prints only:

```text
ann
```

`drop G` is never printed. ASan reports nothing: the fields are dropped once, by the arm's bindings.

## Root cause

`_decide_match_mode` (`src/evaluator/exprs/match.yo`) consumes the scrutinee of any type that is not
implicitly copyable, and the consuming arm's bindings and hidden bindings take over every part. No path
runs the scrutinee's own `Drop` impl: the arm drops the parts, never the whole. The same holds for an arm
that binds nothing by value (`.A => …`, `_ => …` over an enum with a `Drop` impl): the scrutinee is
consumed and its destructor is skipped there too.

## Fix

A value of a type with a `Drop` impl of its own ends whole (`_augment_drop_type_pattern`,
`src/evaluator/exprs/match.yo`), at whatever depth of the pattern it stands:

- an arm that binds none of its parts drops it when the arm is entered (`.A => …`, an or-pattern `(.A | .B(_))`);
- an arm that binds copies of its parts, or borrows below a cell, keeps it to the arm's end and drops it there, at each
  exit of the arm too;
- an arm that would move a part out is E0901, as the destructuring is.

A `match` whose scrutinee is known at compile time (`match(Flag.Down, …)`, `match(Meter(n : i32(6)), { n } => n)`) gave
the value of its arm in place of the `match`, so nothing of the arm was emitted. In code that runs it now runs when the
picked arm ends a value that has a drop (`picked_arm_drops`).

Regression test: `tests/match-consumes-drop.test.yo`.
