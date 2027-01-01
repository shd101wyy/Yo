# An aborted task's captures are dropped when its last handle is released

**Severity:** S2 — `JoinHandle.abort()` drops an aborted task's locals at the abort (VERDICTS-83), but the values its `io.async` body captured stay alive until the task's last handle is released: a captured value's `Drop` runs late, on every backend.

**Fixed (2026-12-31):** a captured value is dropped at the abort with yo-b1c (961fe83f18); the repairing commit was not identified. Pinned in `tests/sys/pipe.test.yo`.

- Filed: 2026-12-04 (lane v84-afa4d, the AFA-4c ruling §4 and §6: the probe `p3` with a captured `Drop` value).
- Status: open when filed. The general question the ruling separates from AFA-4d. AFA-4d walks only the captures that hold a scoped task's handle (`ScopedJoinHandle`), whose drop must abort the child and wait for it; every other capture keeps today's timing.

## Reproducer

Safe code. `p3` with the `Drop` value captured instead of bound in the body:

```yo
{ sleep } :: import("std/sys/timer");
{ yield_now } :: import("std/async/waker");
{ RefCell } :: import("std/sync/refcell");
{ println } :: import("std/fmt");
_Counted :: struct(hits : Rc(RefCell(i32)));
impl(
  _Counted,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      self.hits.*.with_mut(h => {
        h.* = (h.* + i32(1));
      });
    })
  )
);
_holds_captured :: (fn(c : _Counted, io : Io) -> Impl(Future(i32, Io)))(
  io.async({ c }(e : Io) => {
    e.await(sleep(u64(10000), e));
    c.hits.*.with(h => h.*)
  })
);
main :: (fn(io : Io) -> unit)({
  hits := Rc.new(RefCell(i32).new(i32(0)));
  h := io.spawn(_holds_captured(_Counted(hits : Rc.clone(hits)), io));
  io.await(yield_now(io));
  h.abort();
  at_abort := hits.*.with(x => x.*);
  println(`hits at the abort: ${at_abort}`);
  io.await(yield_now(io));
  _r := h.await(io);
  println(`hits after the last handle's release: ${hits.*.with(x => x.*)}`);
});
export(main);
```

Verbatim output (the AFA-4c tree-built compiler, io_uring and `YO_IO_BACKEND=epoll` alike):

```text
hits at the abort: 0
hits after the last handle's release: 1
```

The same probe with `c := _Counted(...)` bound in the body prints `1` at the abort (`tests/sys/pipe.test.yo`, "an aborted task's locals are dropped at the abort").

## Cause

The abort walk (`<block>_frame_walk`, `generate_async_block_state_dispose_function` in `src/codegen/exprs/async.yo`) drops a frame's live locals, newest first, and descends into an embedded child. It does not drop the frame's capture struct: `<block>_frame_release` does, and the cell's dispose calls it at the last release. A task's root-frame captures therefore outlive the abort until the last `JoinHandle` (or the awaiting future) lets go of the task.

## Fix direction

Make the captures the walk's last, oldest entry for every frame, counted in `__yo_walk` with the linger check, as AFA-4d does for captures that hold a `ScopedJoinHandle` (the walk entry after the locals, and `_frame_release` drops them only when the walk has not). That moves the drop timing of every aborted task's captures, so it needs the full battery that VERDICTS-83's change had, on its own lane.
