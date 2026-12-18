# A fused await site stores its wrapper's captures and bundle in frame fields it reads before any suspension

**Severity:** S3. This is performance only, with no wrong behaviour. A cold `std/sys` operation awaited at a fused site pays about 6 instructions it does not need: an inline `stream_write` costs 448.1 instructions where develop's directly awaited `IoFuture` cost 442.1 (+1.4%). Tagged for AFA-9 (`plans/backlog/ALLOCATION_FREE_ASYNC.md`).

- Filed: 2026-12-09 by lane v87-afa8, while measuring the AFA-8 cold-operations PR (`v0287/afa8-cold`).
- Status (2026-12-16): still open after AFA-9 Generation B, which did not change it. The wrapper now places its operation and calls the entry with it (`op := __yo_io_op_new(); e.vtable.*.stream_write(e.ctx, op, …); e.await(__yo_io_op_future(op))`), and the fused site still writes the capture struct and the bundle to `sm-><prefix>capture` and `sm-><prefix>param_0` before reading them back at the call (`std-vs-raw.yo`'s emitted C, v0291/afa9-gen-b). The operation pointer is read after the suspension, so it has to stay a field; the captures and the bundle do not. The fix is a codegen change of its own, unrelated to the operation shape, and the tag "for AFA-9" no longer applies.
- Status before: open, for AFA-9. The coordinator ruled the cold PR's std-vs-raw gate met on the std/raw ratio (1.223 → 1.227) and accepted this absolute cost against the S1 fix.

## Reproducer

Run `scripts/bench/async-vs-libuv/std-vs-raw.yo` in mode `wr_raw` with `perf stat -e instructions:u`. Compile it with a develop compiler against develop's std, then against the cold branch's std.

```bash
yo compile scripts/bench/async-vs-libuv/std-vs-raw.yo --std-path ./std --optimize 2 -o /tmp/sr
MODE=wr_raw perf stat -x, -e instructions:u /tmp/sr
```

With develop `e76065f5b`'s std the run takes 44,208,191 instructions; with the cold std it takes 44,809,128 (100,000 one-byte sends). The C the cold build emits for one loop iteration of `_write_raw` (`--emit-c`) shows where the difference goes:

```c
{
  int32_t __yo_v_sockfd = sm->__capture.__yo_v_fd;
  uint8_t* __yo_v_buf = sm->__capture.__yo_v_buf;
  size_t __yo_v_len = 1ULL;
  __yo_t_... __yo_v_io = sm->__yo_param_0;
  sm->__fz301379_capture = (__yo_t_...){.__yo_v_buf = __yo_v_buf, .__yo_v_io = __yo_v_io, .__yo_v_sockfd = __yo_v_sockfd, .__yo_v_len = __yo_v_len};
}
sm->__fz301379_param_0 = sm->__yo_param_0;
{
  __yo_io_future_t* f = ((...)(*sm->__fz301379_capture.__yo_v_io.__yo_v_vtable).__yo_v_stream_write)(sm->__fz301379_capture.__yo_v_io.__yo_v_ctx, sm->__fz301379_capture.__yo_v_sockfd, ...);
  // await (resumes in state 1)
```

## Root cause

`emit_fused_await` (`src/codegen/exprs/async.yo`, "Await-site fusion, F2") always writes two things to fields of the caller's state machine: the wrapper's capture struct (`sm-><prefix>capture`) and its bundle (`sm-><prefix>param_0`). The wrapper's block then reads them back through `context.sm_capture_slot`. A field is needed only when the block reads a capture after one of its suspensions. In the cold wrapper the block is a single tail await, `io.async((e : Io) => e.await(e.vtable.*.op(e.ctx, ...)))`, and every capture is read while the operation is being built, before the await suspends. Because `sm` escapes, the C compiler cannot drop the stores. The block's own locals already get this treatment (`FusedAwaitSite.cross_ids`, `_block_cross_boundary`); the captures and the bundle do not.

## Fix

When no capture and no bundle read in the fused block crosses one of its suspensions, emit the capture struct and the bundle as C locals in a C block enclosing the site, and point `sm_capture_slot` at the local. This is the same analysis `cross_ids` uses for locals. A resume jumps past the locals' initialisation, which is sound in C11 for non-VLA types because nothing reads them after the suspension. A site whose block uses a capture after a suspension keeps the fields.

Acceptance:
- `std-vs-raw`'s `wr_raw` returns to develop's 442 instructions per send;
- the fused-await tests (`tests/async/fusion.test.yo`) and the codegen-bootstrap corpus are unchanged;
- a new test in `tests/async/fusion.test.yo` checks that a wrapper which reads a capture after a suspension still reads its value.
