# A local bound to a recursive call has the erased C type

**Severity:** S2 — boxing a recursive call's future after binding it to a local (`f := fib(...); io.await(BoxFuture.new(f))`) passes `check` and fails in the C compiler.

**Found by:** ALLOCATION_FREE_ASYNC AFA-7, writing the test for E0936 through a local (`issues/fixed/2026-12-08-a-recursive-await-through-a-local-passes-check-and-emits-c-that-does-not-compile.md`).

## Reproducer

```yo
{ println } :: import("std/fmt");
fib :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => cond(
    (n < i32(2)) => n,
    true => {
      f := fib(n - i32(1), io);
      io.await(BoxFuture.new(f)) + i32(1)
    }
  ))
);
main :: (fn(io : Io) -> unit)({
  println(io.await(fib(i32(5), io)));
});
export(main);
```

`f := BoxFuture.new(fib(n - i32(1), io))` (the box where the local is bound, E0936's repair) compiles and runs.

E0936's repair does not always land on the local. In a cycle of two functions, the edge it boxes is the first await by site, so `yo fix` on

```yo
{ println } :: import("std/fmt");
ping :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => cond(
    (n < i32(1)) => n,
    true => (io.await(pong(n - i32(1), io)) + i32(1))
  ))
);
pong :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => {
    g := ping(n, io);
    io.await(g)
  })
);
main :: (fn(io : Io) -> unit)({
  println(io.await(ping(i32(5), io)));
});
export(main);
```

boxes `pong(n - i32(1), io)` in `ping`. That breaks the cycle and `check` passes, but `g` is still bound to a call of `ping` while `ping`'s body is evaluated. The C fails with the same error (`sm->var_g_… = …_fut_t`). Before AFA-7, `check` passed on this program unrepaired and the C failed the same way.

## Error

On AFA-7's stage 1 (and the v0.2.85 release, where the unboxed form fails the same way):

```
error: assigning to '__yo_t_8262228112350054471 *' (aka 'struct __yo_t_8262228112350054471_struct *') from incompatible type '_file____home_temp_131967004176769835340_fut_t' (aka 'struct _file____home_temp_131967004176769835340_fut_t_struct')
```

## Root cause

While a function's own body is evaluated, a call of that function has the declared result type, `Impl(Future(i32))`, unresolved. A local bound to it gets that type, whose C spelling is the erased future interface pointer (`get_type_string`'s fallback for an unregistered future `SomeT`), while the call's C value is the instance's capture struct (`<block>_fut_t`). A direct operand avoids this through `awaited_future_c_type_override` (the callee's emitted return), which no local declaration consults.

## Recommendation

Declare a local initialized by a direct call with the callee's emitted future type (`awaited_future_c_type_override`), as the await and spawn paths do; or resolve the local's type once the callee's body type is known (`await_graph_note_function`).
