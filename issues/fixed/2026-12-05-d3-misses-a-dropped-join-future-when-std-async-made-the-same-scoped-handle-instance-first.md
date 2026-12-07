# D3 misses a dropped `join` future when another module made the same `ScopedJoinHandle` instance first

**Severity:** S2 — `yo check` accepts a program that drops the future `ScopedJoinHandle.join` returns, where `yo compile` and `yo test` report it. The miss needs the specialization of `join` for that handle type to have been made first by another module: std/async's `timeout` makes it for `ScopedJoinHandle(i32)` once std starts scoped children, and any module can make it for any type. Filed 2026-12-05 as "when std/async made the same instance first"; the cause is not specific to std.

**Found by:** ALLOCATION_FREE_ASYNC AFA-6 part B (`v85/afa-6b`). Its std `timeout` starts its deadline with `io.spawn_scoped`, and the deadline's result type is `i32`. After that change, the cli case `check-a-future-holding-a-scoped-handle-is-awaited` stopped reporting its error.

## Reproducer

Two modules and any std. The first makes the `ScopedJoinHandle(i32)` instance of `join` and joins it; the second makes a handle of the same type and drops the join future:

```yo
// makes-join-first.yo
_async :: import("std/async");
seven :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(7)));
joins_a_scoped_seven :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    h := io.spawn_scoped(seven(io));
    match(io.await(h.join(io)), .Some(v) => v, .None => i32(0))
  })
);
export(joins_a_scoped_seven);
```

```yo
// main.yo
_async :: import("std/async");
{ joins_a_scoped_seven } :: import("./makes-join-first.yo");
one :: (fn(io : Io) -> Impl(Future(i32)))(io.async((io : Io) => i32(1)));
drops_the_join :: (fn(io : Io) -> Impl(Future(unit)))(
  io.async((io : Io) => {
    _ := joins_a_scoped_seven;
    h := io.spawn_scoped(one(io));
    j := h.join(io);
  })
);
main :: (fn(io : Io) -> unit)({
  io.await(drops_the_join(io));
});
export(main);
```

## Observed (the v0.2.84 release binary and the batch-1 union `8341f8109`)

- `yo check main.yo` passes: `check: main.yo — evaluator OK`.
- `yo compile main.yo` fails, as it should:

  ```text
  error: The future `j` holds a scoped task's handle and is dropped here without being awaited
    --> main.yo:13:5
    |
  13 |     j := h.join(io);
    |     ^
  help: await it: `io.await(j)`
  ```

- With a `u8` child in the first module, `yo check` reports the error too: the second module's call then gets a specialization of its own.

## Root cause

Five probes on the compiler built from the union with AFA-6 part B's std established the chain (`eprintln` at the note, the spawn, the `io.async` registration, the future-producing call and the specialization cache):

1. **The note runs.** std's first `io.spawn_scoped` notes the `ScopedJoinHandle` struct (`note_scoped_handle_type`); every instance shares that struct id.
2. **The first evaluation has the origin.** The `join` body evaluated for std's deadline registers its `io.async` future with the origin `__yo_scoped_task`.
3. **The later call is a cache hit.** The specialization of `join` for `ScopedJoinHandle(i32)` is stored during std/async's definition-time trial of `timeout`. The user's `h.join(io)` finds it and evaluates no body.
4. **The call's result has no origin.** A call result gets the body's future as its resolution in two bridges of `_evaluate_funcval_runtime_call` (`src/evaluator/calls/function.yo`), each reading the body's ExprInfo stamp from the current table. `yo check` gives each module its own ExprInfo table and drops it when the module finishes, so a later module's call that the cache serves finds no stamp, and its result stays the bare declared `Impl(Future(Option(T)))`.
5. **D3 reads the origin of the type.** `type_holds_scoped_handle` finds no `__yo_scoped_task` in it, and the drop is scheduled.

`yo compile` and `yo test` share one table for the whole program, so there the stamp is present and the error is reported. The reserved entry does not travel by the other route a returned future's places take (`fn_future_result_origins`): it names no parameter, and `origin_of` lists places only.

The cause first written here, a first computation without the reserved entry, was wrong: the entry is there from the first evaluation on.

## Fix

A cached specialization carries its body's result. `SpecializedFunctionCache` (`src/evaluator/context.yo`) gains `body_result`: the evaluated body's type with one `SomeT`-with-resolution level unwrapped, which is what the bridges read from the stamp. `_store_specialization_cache` (`src/evaluator/calls/helper.yo`) records it while the body's stamp is in the minting module's table, and `specialized_body_result` finds it by the specialization's function id.

`_evaluate_funcval_runtime_call` (`src/evaluator/calls/function.yo`) bridges a call result to the callee's body in two arms, the inline FuncVal arm's re-bridge and the method-dispatch arm. Both read the body's result through one function now, `specialized_body_type`: the body's stamp when the current table has it, else the cache's record. So a call served from the cache in a later module gets the resolution the call that minted it got, and with it the origin. A first version patched only the first of the two arms, and the new cli case still passed `yo check` on its stage 1: that is how the second was found.

A call whose stamp is present takes the same path as before: `yo compile`, `yo test` and the emitted C do not change.

## Test

`tests/cli-cases/check-d3-holds-for-a-join-future-whose-instance-another-module-made-first` is the reproducer above, through `yo check`. Before the fix it reads rc 0 and no error; after it, rc 1 and the two lines of D3.

With the std of AFA-6 part B, `tests/cli-cases/check-a-future-holding-a-scoped-handle-is-awaited` passes again against its recorded golden.
