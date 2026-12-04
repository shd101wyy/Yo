# An aborted task keeps a fused wrapper's locals until its last handle is released

**Severity:** S3 — a `Drop` local of a wrapper that await-site fusion inlined into its caller is dropped when the aborted task's last reference goes, not at `JoinHandle.abort()`. Nothing leaks and nothing is dropped twice, but a resource the local owns (a socket, a lock guard) is held for as long as anyone keeps the handle.

Filed 2026-12-02 by the v84-afa3 lane (ALLOCATION_FREE_ASYNC AFA-3). The AFA-2 base (`4c7d908a7`) and the AFA-3 branch behave the same: it predates AFA-3.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");
{ sleep } :: import("std/sys/timer");

(mut(g_drops) : i32) = i32(0);
Res :: struct(n : i32);
impl(
  Res,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      g_drops = (g_drops + i32(1));
    })
  )
);

// No loop and one await: the await in `outer` fuses it.
stuck :: (fn(io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => {
    r := Res(n : i32(7));
    io.await(sleep(u64(60000), io), io);
    r.n
  })
);
outer :: (fn(io : Io) -> Impl(Future(i32, Io)))(
  io.async((io : Io) => {
    l := Res(n : i32(1));
    v := io.await(stuck(io), io);
    v + l.n
  })
);

main :: (fn(io : Io) -> unit)({
  h := io.spawn(outer(io), io);
  io.await(yield_now(io), io);
  h.abort();
  d1 := g_drops;
  println(`after abort: dropped ${d1}`);
  _out := h.await(io);
  d2 := g_drops;
  println(`joined: dropped ${d2}`);
});
export(main);
```

```text
after abort: dropped 1
joined: dropped 2
```

Expected `after abort: dropped 2`: the sleep is taken back at the abort (its cancel succeeds), so the abort walk runs then and should drop every local of the suspended frame. With `YO_ASYNC_FUSION=0`, or with a loop in `stuck` (which keeps it from fusing), both locals are dropped at the abort.

## Root cause

The abort walk (`<block>_frame_walk`, emitted by `src/codegen/exprs/async.yo`) drops the frame's own locals by its `__yo_walk` counter, and an embedded child's through the child's walk. A fused site's fields are released only by `_emit_fused_sites_dispose`, which emits them into `<block>_frame_release`: under `if (sm->__fz<N>_live)`, after the walk's leftovers. The walk never looks at a live fused site, so its locals wait for the release, which runs when the task's last reference is dropped.

## Fix direction

Have the frame walk drop a live fused site's cross-boundary locals (innermost first, before the frame's own) and clear `__fz<N>_live`, so the release finds nothing left. Test: the reproducer above as a case in `tests/async/fusion.test.yo`, asserting both drops right after `h.abort()`.
