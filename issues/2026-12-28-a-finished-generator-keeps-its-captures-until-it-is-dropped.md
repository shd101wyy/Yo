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

`YO_EMIT_VIA=tree`, the default, prints `finished`, then `drop cap`. The design says the other order: "Every exit (the
body's end, `return`, a failed `try`) drops what is still owned before it sets the finished state; a finished generator
drops nothing" (GENERATORS G9, and COROUTINES C9 for a completed coroutine).

## Root cause

The evaluator schedules the drop of an owned capture at the body's end, as it does for an `FnOnce` closure.
`emit_frame_step_body` (`src/codegen/async/state-machine.yo`) skips those drops ("An owned capture list's drops belong
to the dispose"), and the generator's `<G>_drop` runs `_emit_frame_capture_drops` in every state, the finished one
too.

## What is right

The lowered body has the drops where the evaluator scheduled them, before its `return`, so a step printed under
`YO_EMIT_VIA=yir` follows G9 (`tests/cli-cases/emit-via-yir-prints-steps`). The tree emitter is wrong until it is
deleted, or until the skip is taken out for a `gen` and a `coro`: the drops then set the captures' move flags, which
`<G>_drop` reads already. An `io.async` body has the same skip. Whether a task drops its captures when it completes or
when its block is released is decided with piece F4.
