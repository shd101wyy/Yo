# A finished generator keeps its captures until it is dropped

**Severity:** S3 — a value is dropped later than the design says: a generator or a coroutine that has ended still
holds the captures its body did not move, so a `Drop` impl runs when the generator itself is dropped. Nothing leaks and
nothing is dropped twice.

Found with the printing of steps from their lowered bodies (LOWERED_IR §14.4 step 3, piece F1): the two emitters drop at
different times.

## Symptom

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
D :: struct(name : String);
impl(D, Drop(drop : ((self : &mut Self) -> println(`drop ${self.name}`))));
g :: (fn(d : D) -> Impl(Iterator(Item := i32)))(
  gen({ d }() => {
    yield(i32(d.name.len()));
  })
);
main :: (fn() -> unit)({
  mut(a) := g(D(name : String.from("cap")));
  _x := a.next();
  _y := a.next();
  println("finished");
});
export(main);
```

`YO_EMIT_VIA=tree`, the default until v0.2.98, printed `finished`, then `drop cap`. The design says the other order: "Every exit (the
body's end, `return`, a failed `try`) drops what is still owned before it sets the finished state; a finished generator
drops nothing" (GENERATORS G9, and COROUTINES C9 for a completed coroutine).

## Root cause

The evaluator schedules the drop of an owned capture at the body's end, as it does for an `FnOnce` closure.
`emit_frame_step_body` (`src/codegen/async/state-machine.yo`) skips those drops ("An owned capture list's drops belong
to the dispose"), and the generator's `<G>_drop` runs `_emit_frame_capture_drops` in every state, the finished one
too.

## Fixed

In v0.2.99, with the deletion of the printer that walked the evaluated tree. The lowered body has the drops where the
evaluator scheduled them, before its `return`, so every step follows G9
(`tests/cli-cases/emit-via-yir-prints-steps`). It was right from v0.2.98 for what the new printer wrote.
