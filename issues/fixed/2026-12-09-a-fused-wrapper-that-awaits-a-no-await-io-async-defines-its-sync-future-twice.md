# A fused wrapper that awaits a no-await `io.async` defines its sync future twice

**Status:** fixed (v0.2.96)

**Severity:** S2 — a valid program fails in the C compiler: an `io.async` wrapper whose one await's operand is a no-await `io.async` block, awaited where await-site fusion runs the wrapper in its caller, emits that block's sync future (`<block>_sync_fut_t` and its functions) twice. `YO_ASYNC_FUSION=0` compiles it.

- Filed: 2026-12-09 (lane v87-afa8, while checking which `std/sys` wrappers fuse for AFA-8's cold operations).
- It reproduced on the v0.2.85 seed and on develop `e76065f5b`.

## Reproducer

`tmp/fixme.yo`:

```yo
pragma(Pragma.AllowUnsafe);
{ println } :: import("std/fmt");
w1 :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((e : Io) => e.await(io.async((f : Io) => n)))
);
main :: (fn(io : Io) -> unit)({
  println(io.await(io.async((e : Io) => e.await(w1(i32(3), e)))));
});
export(main);
```

```text
$ yo compile tmp/fixme.yo
fixme.c:1448:8: error: redefinition of '_file____tmp__temp_100932210494574602120_sync_fut_t_struct'
fixme.c:1371:8: note: previous definition is here
fixme.c:1455:6: error: redefinition of '_file____tmp__temp_100932210494574602120_sync_fut_t_set_effect'
fixme.c:1462:6: error: redefinition of '_file____tmp__temp_100932210494574602120_sync_fut_t_resume'
fixme.c:1474:6: error: redefinition of '_file____tmp__temp_100932210494574602120_sync_fut_t_dispose'
fixme.c:1477:6: error: redefinition of '_file____tmp__temp_100932210494574602120_sync_fut_t_init'
$ YO_ASYNC_FUSION=0 yo compile tmp/fixme.yo   # compiles; prints 3
```

`YO_DEBUG_FUSION=1` reports the await of `w1(i32(3), e)` as `fused`.

## Root cause

The inner `io.async((f : Io) => n)` has no await, so its future is a sync future (`generate_io_async_sync_call`). Its definition is emitted once when `w1`'s own body is generated and once more when the fused site generates `w1`'s block in the caller's frame (`emit_fused_await`); the second emission does not consult whatever registry deduplicates the first.

## Fix

The definition is a function of its own, `_define_sync_future` (`src/codegen/exprs/async.yo`), called once for each future:
the frame it registers (`frame_infos`) says that it was. Test: `tests/async/fusion.test.yo`.
