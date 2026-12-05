# D3 misses a dropped `join` future when std/async made the same `ScopedJoinHandle` instance first

**Severity:** S2

**Found by:** ALLOCATION_FREE_ASYNC AFA-6 part B (`v85/afa-6b`). Its std `timeout` starts its deadline with `io.spawn_scoped`, and the deadline's result type is `i32`. After that change, the cli case `check-a-future-holding-a-scoped-handle-is-awaited` stopped reporting its error. This blocks part B. develop's std is not affected: no std function there starts a scoped child.

## Reproducer

Use `tests/cli-cases/check-a-future-holding-a-scoped-handle-is-awaited/fixture/main.yo`, checked against the std of `v85/afa-6b`:

```yo
_async :: import("std/async");
one :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(1)));
drops_the_join :: (fn(io : Io) -> Impl(Future(unit)))(
  io.async((io : Io) => {
    h := io.spawn_scoped(one(io));
    j := h.join(io);
  })
);
main :: (fn(io : Io) -> unit)({
  io.await(drops_the_join(io));
});
export(main);
```

## Observed

- With `v85/afa-6b`'s std, `yo check main.yo` passes: `check: main.yo — evaluator OK`.
- With develop's std it fails, as it should:

  ```
  error: The future `j` holds a scoped task's handle and is dropped here without being awaited
  help: await it: `io.await(j)`
  ```

## What is known

- **It depends on the instance.** If `one` returns `u8` instead of `i32`, the same std reports the error. std's `timeout` makes its deadline a `ScopedJoinHandle(i32)`, because `io.await(IO_timer.sleep(ms, io))` is an `i32`. So the miss happens only when the user's handle is the same `ScopedJoinHandle(i32)` instance that std/async built and joined first.
- **Only `timeout` triggers it.** Deleting `timeout` from std/async brings the error back; deleting `select` does not.
- **The module matters.** The same pattern in the user's own module does not reproduce: a function that starts and joins a scoped `i32` child before `drops_the_join`, generic or not, still reports D3. So the trigger is the instance being made inside std/async, the module that defines `ScopedJoinHandle.join`.
- **Likely cause** (not confirmed). `join`'s future type (its origin, which must carry `SCOPED_TASK_ROOT` through the `{ self }` capture) is computed once per `ScopedJoinHandle` instance. The first computation happens in std/async's evaluation of `timeout`'s body, without the reserved entry, and the user's call reuses that cached type. Two possible ways the entry goes missing there: `note_scoped_handle_type` does not run for the deadline's `io.spawn_scoped` (for example, `expr_info_table_get` of the call is empty in that evaluation), or the capture's borrows are taken before the struct is noted.
- **A related symptom.** Moving the deadline into a named helper `_deadline_task(ms, io) -> Impl(Future(unit, Io))` gives `E0601 Cannot unify incompatible types: "i32" and "unit"` at the helper's `io.await`.

## Test

`tests/cli-cases/check-a-future-holding-a-scoped-handle-is-awaited`. Run with part B's std it reads NO-GOLDEN ("stdout_keep_match matched nothing").

## Next step

Find where `join`'s future type for an instance is cached, and check whether the deadline's `io.spawn_scoped` in std/async's `timeout` reaches `note_scoped_handle_type`. The fix belongs in the evaluator. Changing the deadline's result type would only hide the miss for a different instance.
