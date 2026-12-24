# An exit in a later copy of an unrolled loop skips the drop of a local moved after it

**Severity:** S2 — a leak, once per such exit.

- Filed 2026-12-24 by the `control` lane of the lowered form.
- Status: fixed on `v0294/unrolled-step`, test `tests/unrolled-loop-exits.test.yo`. Seen with a develop stage 1 of
  2026-12-23.

## Reproducer

```yo
{ println } :: import("std/fmt");
D :: struct(n : i32);
impl(
  D,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      println(`drop ${self.*.n}`);
    })
  )
);
sink :: (fn(d : D) -> unit)({
  println(`sink ${d.n}`);
});
f :: (fn(k : i32) -> unit)({
  d := D(n : k);
  mut(i) :: 0;
  while(comptime(i < 3), i = (i + 1), {
    if(k == i32(i), {
      return;
    });
  });
  sink(d);
});
main :: (fn() -> unit)({
  f(i32(0));
  f(i32(1));
});
export(main);
```

It prints `drop 0` and nothing for `f(1)`. Expected: `drop 0`, `drop 1`.

## Cause

`_m3_attach_to_returns` (`src/evaluator/exprs/begin.yo`) gives each `return` before a local's move that local's drop. It
walks the written tree, which for an unrolled loop is the first copy; the later copies are clones recorded on the loop.

## Fix

The walk enters the recorded copies and their steps. They share the source positions the exits are ordered by, so a move
inside the loop ends the walk with the copy that made it.
