# An `unwind` from a handler written inside a fused block escapes the fused site

**Status:** RETIRED 2026-12-08 (lane v86-e5, ERRORS_AS_VALUES E-5): `ctl` and `unwind` are deleted, and with them the mechanism this bug lives in; a failure is a `Result` value now.

**Severity:** S2 — a single-await wrapper whose block installs a handler that unwinds resolves its future correctly on its own and loses the value once a task awaits it inline (the fused lowering): the task is aborted, a join reads `.None`, and a plain function awaiting it exits with `unhandled effect unwind escaped to top level` (rc 134) for an unwind that was handled.

- Filed: 2026-12-06 by lane v85-e6b (ERRORS_AS_VALUES E-6b), while converting
  `tests/async/fusion.test.yo`: a handler that used to reach a task through its row can only be installed
  inside the task's own body now, and in a fusable wrapper that is a fused block.
- Reproducer: `issues/repros/2026-12-06-an-unwind-from-a-handler-written-inside-a-fused-block-escapes-the-fused-site.yo`.
- Compiler: v0.2.84 (the seed) and the v0.2.85 tree built from it: the same output.

## Symptom

```text
$ yo compile issues/repros/2026-12-06-an-unwind-from-a-handler-written-inside-a-fused-block-escapes-the-fused-site.yo --std-path ./std --optimize 2 -o /tmp/fz && /tmp/fz; echo rc=$?
direct -1
spawned Some(-1)
spawned from a task -2
inline, the task spawned None
unhandled effect unwind escaped to top level
rc=134
```

`ALGEBRAIC_EFFECTS.md` ("Semantics"): when the handler that unwinds is installed in an `io.async` block,
the value resolves that block's future. The last two lines should be `inline, the task spawned Some(-2)`,
`inline -2`, `rc=0`. The same program compiled with `YO_ASYNC_FUSION=0` prints exactly that.

## Reproducer

```yo
_leaf :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => n)
);
guarded :: (fn(n : i32, io : Io) -> Impl(Future(i32)))({
  k := (n + i32(1));
  io.async((io : Io) => {
    exn := Exception(
      throw : (
        err -> {
          unwind(i32(-1));
        }
      )
    );
    r := io.await(_leaf(k, io));
    cond(
      (r > i32(100)) => exn.throw(dyn(Box.new(Boom(msg : `too big`)))),
      true => r
    )
  })
});
inline_task :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    v := io.await(guarded(i32(200), io));
    v * i32(2)
  })
);
```

`inline_task` awaits `guarded` directly, so `guarded` (a prologue and one await) is fused into it:

```text
fusion: <reproducer>:53:11 fused (callee <reproducer>:27:11)
```

`io.spawn(inline_task(io))` then yields `.None`, and `io.await(inline_task(io))` in `main` aborts the
process. Awaiting `guarded` from a plain function, spawning it, or spawning it from inside a task each read
`-1`.

## Root cause

1. `async_wrapper_fusion_verdict` (`src/expr-traversal.yo`) rejects a block that unwinds through
   `evaluated_body_contains_unwind`, which skips function and closure boundaries. A handler literal written in
   the block passes: its `unwind` is inside the handler's own `=>`, so the wrapper is fusable.
2. The fused lowering (`src/codegen/exprs/async.yo`) emits the block's abort points without the block's unwind
   catch. After the call that threw, the awaiting task's step function reads:

   ```c
   if (__yo_effect_escaped) {
     sm->__yo_fs = -2;  // -2 = escaped
     return __YO_STEP_ABORTED;
   }
   ```

   The same block lowered as its own state machine has, at each of its three abort points:

   ```c
   if (__yo_effect_escaped) {
     if (__yo_unwind_target == 3273995410479625095ULL) {
       // One of this block's handlers unwound: the value resolves the future.
       __yo_unwind_target = 0;
       __yo_effect_escaped = 0;
       memcpy(__yo_res, __yo_unwind_value, sizeof(*__yo_res));
       ...
       sm->__yo_fs = -1;  // -1 = completed
       return __YO_STEP_READY;
     }
     sm->__yo_fs = -2;  // -2 = escaped
     return __YO_STEP_ABORTED;
   }
   ```

   (`emit_sm_unwind_catch`, from `_sm_unwind_catch_for`: "How the block catches the unwinds of handlers
   written in its own body ... such an unwind resolves the block's future".) The fused site never calls it.
3. So the task is left in state -2 with the unwind still in flight (`__yo_unwind_target` and
   `__yo_effect_escaped` are set). A join reads the abort as `.None`; a plain function awaiting the task takes
   the unwind over, has no handler for it, and reports the escape.

Fusion's own rule for a `return` in the block is the model (§3.1 rule 6 of the plan): the site takes the value
and the caller goes on. A handler's `unwind` written in the block should do the same.

## Fix direction

Emit the fused block's unwind catch at each of its abort points: resolve the site with the unwound value
through the site's exit, releasing the site's capture once. Until then a block that installs a handler whose
body unwinds can be rejected for fusion ("the block's own handler unwinds"): it keeps the state-machine path,
which is right. A test with the reproducer's five shapes goes with the fix; with `YO_ASYNC_FUSION=0` it passes
today.

## Workaround

Compile with `YO_ASYNC_FUSION=0`; or let the handler `panic` instead of unwinding; or return the failure as a
`Result` value.
