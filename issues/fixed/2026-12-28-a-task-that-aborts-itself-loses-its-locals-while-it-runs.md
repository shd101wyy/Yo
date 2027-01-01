# A task that aborts itself loses its locals while it runs

**Severity:** S2

**Status:** fixed (v0.2.98, when the lowered bodies became the default printer, `plans/backlog/LOWERED_IR.md` step 4a). The tree
emitter, which `YO_EMIT_VIA=tree` still asks for in v0.2.98, keeps the fault until step 4b deletes it. Test:
`tests/async/self-abort.test.yo` (three shapes; each fails under AddressSanitizer with v0.2.97 and with the tree emitter).

A task that reaches its own `JoinHandle` can abort itself between two awaits. The abort walk drops the locals of
its frame at once, and the body goes on with them. This program prints `after the abort: ` and no text:

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ RefCell } :: import("std/sync/refcell");
{ yield_now } :: import("std/async/waker");
Slot :: Rc(RefCell(Option(JoinHandle(unit))));
aborts_itself :: (fn(slot : Slot, io : Io) -> Impl(Future(unit)))(
  io.async({ slot }(e : Io) => {
    held := `a text on the heap ${i32(1)}`;
    e.await(yield_now(e));
    slot.*.with(h => match(h, .Some(handle) => handle.abort(), .None => ()));
    println(`after the abort: ${held}`);
  })
);
main :: (fn(io : Io) -> unit)({
  slot := Slot.new(RefCell(Option(JoinHandle(unit))).new(.None));
  h := io.spawn(aborts_itself(slot.clone(), io));
  slot.*.with_mut({ h }(at) => {
    at.* = .Some(h);
  });
  io.await(yield_now(io));
  io.await(yield_now(io));
  slot.*.with_mut(at => {
    at.* = .None;
  });
});
export(main);
```

## Cause

`__yo_future_abort` runs the walk of the frame whatever the task is doing. The state in the frame is the number of
the last suspension, so a frame whose body runs looks like one that is suspended there. The move flags keep the
walk from dropping a value twice; nothing keeps the body from reading one after its drop.

## Fix

Fixed in v0.2.99, with the deletion of the printer that walked the evaluated tree. A step printed from its lowered
body (piece F5 of `plans/backlog/LOWERED_IR.md` §14.4) says in
its frame that the body runs (`STATE_RUNNING`, `src/codegen/shared/step.yo`). The walk finds nothing to drop, the
body runs to its next await or its end and drops what it owns, and the task is released from there. The CLI case
`emit-via-yir-prints-tasks` has such a task.
