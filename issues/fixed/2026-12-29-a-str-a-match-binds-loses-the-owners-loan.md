# A `str` a `match` binds loses the owner's loan

**Severity:** S1 — use after free in safe code, accepted by both borrow checkers.

Found 2026-12-29. v0.2.95 and develop at `62a402d374` accept it.

## Reproducer

`issues/repros/2026-12-29-a-str-a-match-binds-loses-the-owners-loan.yo`:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
f :: (fn(a : &str, u : unit) -> unit)(println(a));
main :: (fn() -> unit)({
  mut(y) := String.from("a heap allocated string, long enough");
  f(match(y.as_str(), v => v), y.push_str(" and longer and longer and longer and longer"));
});
export(main);
```

`yo check` accepts it; under `--sanitize address` it is a
`heap-use-after-free`. With `y.as_str()` or a `cond` as the first argument it is
E0910.

## Root cause

The lowered body of a `match` on a `str` copied the `str` out of its place into
the hidden scrutinee and again into the binding (`_scrutinee`, `_how`,
`src/evaluator/yir-build/match.yo`), since a `str` needs no explicit copy. An
arm that yields the binding then stored a `str` value in a `&str` destination:

```text
[yir] fault V4: body a.yo:4:24: s5: the value has type str and its destination _2 has type &str
[loan-facts] no verdict on a.yo:4:24: pass=skip:refused
```

A body with no verdict is judged by the tree checker alone, which loses the loan
through the same binding.

## Fix

A `str` scrutinee stays in its place, and a binding of a `str` part is lent
(a `&` to the part). The body has a verdict and the loan pass refuses the
program.

The same fault hid the views of temporaries of
`2026-12-29-a-view-that-leaves-an-inner-construct-is-read-after-its-temporary-is-released.md`.

The tree checker still loses the loan; it decides only where the loan pass gives
no verdict.

## Test

`tests/borrow-spelling.test.yo`, "A `str` a `match` binds keeps its owner's
loan".
