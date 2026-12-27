# `recur(e)` in an `io.async` lambda that awaits passes the check and emits C that does not compile

**Severity:** S1: in a `coro` body the call is left out and the coroutine completes with its argument (found while fixing); S2 in the reported form, where the C does not compile.

**Status:** fixed (v0.2.96).

- Filed: 2026-12-25, found while checking what the builder of lowered bodies may say of a future's own `recur`.
- Affects: the seed v0.2.93 (run). Status: open.

## Reproducer

[`issues/repros/2026-12-25-recur-in-an-async-lambda-that-awaits-passes-check-and-emits-c-that-does-not-compile.yo`](repros/2026-12-25-recur-in-an-async-lambda-that-awaits-passes-check-and-emits-c-that-does-not-compile.yo):

```yo
{ println } :: import("std/fmt");
(mut(g_left) : i32) = i32(0);
one :: (fn(io : Io) -> Impl(Future(i32)))(io.async((_e : Io) => i32(1)));
lam :: (fn(io : Io, n : i32) -> Impl(Future(i32)))(
  io.async((e : Io) => {
    a := e.await(one(e));
    cond(
      (g_left <= i32(0)) => (n + a),
      true => {
        g_left = (g_left - i32(1));
        i32(1) + recur(e)
      }
    )
  })
);
main :: (fn(io : Io) -> unit)({
  g_left = i32(2);
  r := io.await(lam(io, i32(40)));
  println(`${r}`);
});
export(main);
```

```
arec2.c:10437:13: error: initializing 'int32_t' (aka 'int') with an expression of incompatible type '__yo_t_8965817655138022598' (aka 'struct __yo_t_8965817655138022598_struct')
 10437 |     int32_t _file____home_temp_13782527223884463291 = (sm->__yo_param_0);
```

## Expected and actual

The same lambda without its `await` works: it is emitted as a plain C function, and `recur(e)` is a call of it with the same capture record (`tests/closure-capture-list.test.yo`, `_cl_recur_lambda`). With an `await` the body is a state machine and there is no such function. Actual: the store takes the lambda's parameter (`sm->__yo_param_0`, the `Io`) where the result of the call belongs. Expected: a diagnostic, since a call that returns the awaited value would have to suspend, or a lowering that awaits a new instance of the lambda.

## Root cause

Not traced. The value of `recur(e)` in a suspending body is read from the state machine's parameter slot, so the call itself is dropped on the state-machine path of the emitter (`src/codegen/async/`).

## Notes for the builder of lowered bodies

`_call_own_closure` (`src/evaluator/yir-build/calls.yo`) counts `recur` in the body of a future or a generator as unlowered.

## Fix

A body that awaits is a state machine, so there is no function that `recur` could call: the emitter wrote the call's arguments without a
callee, `(sm->__yo_param_0)`. In a `gen` or a `coro` body it was the same, and there the types could agree: a coroutine whose resume and
result types are both `i32` compiled, and `return(recur(a))` completed it with `a`. That was wrong code.

A suspending call of the body would await its own frame inside itself, which E0936 rejects for a call by name. So `recur` in an
`io.async` body that awaits is E0936 (`reject_recur_of_suspending_body`), and in a `gen` or `coro` body E0943
(`reject_recur_in_gen_body`). The help says to call the function that returns the future by its name, boxed. A body that never awaits is
a plain function and keeps its `recur`. Test: `tests/cli-cases/check-a-recur-in-a-body-that-suspends-is-rejected`.
