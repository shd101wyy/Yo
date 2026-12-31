# A call through a `Dyn` made on a thread reaches a non-`Sync` global: a data race from safe code

**Severity:** S1 — safe code, accepted by `yo check`, races on a global between two threads.

**Found:** 2026-12-29, by an independent test of the thread-safety rules. v0.2.93 accepts it too. **Status:** FIXED (v0.2.96).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ Cell } :: import("std/sync/cell");
{ Thread } :: import("std/thread");
G := Cell(i32).new(i32(0));
Bump :: trait(bump : (fn(self : &Self) -> unit));
B :: struct(n : i32);
impl(
  B,
  Bump(
    bump : (fn(self : &Self) -> unit)({
      for(i32(0) .. i32(100000), i => {
        G.set(G.get() + i32(1));
      });
    })
  )
);
main :: (fn() -> unit)({
  t := Thread(unit).spawn((io : Io) => {
    b := B(n : i32(1));
    (d : &Dyn(Bump)) = dyn(&b);
    d.bump();
  });
  B(n : i32(1)).bump();
  t.join();
  println(`${G.get()}`);
});
export(main);
```

`yo check` passed; ThreadSanitizer reports the race on `G`.

## Root cause

Rule D1's walk (`_gr_walk`, `src/evaluator/effects/mutation-summary.yo`) follows the static call graph. A call through a vtable slot has no body to follow. The vtable was walked where it is built only for a `Dyn` that names `Send` or `Sync` (`_require_send_dyn_methods_reach_no_global`), which is the one that can cross threads. A `Dyn` without a marker that is built and called on the thread was seen by neither.

## Fix

The walk takes every method of the vtable of each `dyn(...)` it passes (`_gr_vtable_reach`), called or not, and records them as the function's callees. A `Dyn` made elsewhere reaches a thread only if its type names `Send` or `Sync`, and that one is refused where it is made.

Test: `tests/parallelism-soundness.test.yo`, the three "makes a trait object" blocks and their canary.
