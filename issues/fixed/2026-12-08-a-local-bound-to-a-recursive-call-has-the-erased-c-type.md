# A local bound to a recursive call has the erased C type

**Severity:** S2 — boxing a recursive call's future after binding it to a local (`f := fib(...); io.await(BoxFuture.new(f))`) passes `check` and fails in the C compiler.

**Status:** fixed in v0.2.98 by the new printer; the old one went in v0.2.99. Test: `tests/c-of-lowered-bodies.test.yo`.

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

## The `Impl(Fn(...))` shape (2026-12-12)

The same holds for a closure result. Since
[`2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c`](fixed/2026-12-11-a-recursive-function-returning-impl-fn-emits-invalid-c.md)
the recursive call's own temp is declared with the callee's emitted return
(`emitted_return_type_string`, `src/codegen/exprs/other-fn-call.yo`), but a
local bound to it still takes the binding's type, the unresolved SomeT:

```yo
{ println } :: import("std/fmt");
mk :: (fn(n : i64) -> Impl(Fn(x : i64) -> i64))(
  cond(
    (n == i64(0)) => Impl(Fn(x : i64) -> i64)(x),
    true => {
      g := mk(n - i64(1));
      g
    }
  )
);
main :: (fn() -> unit)({
  f := mk(i64(2));
  println(`${f(i64(10))}`);
});
export(main);
```

```text
error: initializing 'void *' with an expression of incompatible type '__yo_t_17311196710338338070' (aka 'struct __yo_t_17311196710338338070_struct')
```

Declaring the local from the call temp's spelling would fix this program
but not a call of `g` (or of `mk(n - 1)`) in the body, which dispatches on
the SomeT (`issues/2026-12-10-a-recursive-calls-impl-iterator-result-has-no-methods-in-the-functions-own-body.md`).
Both need the evaluator to type the body's uses of the recursive call by the
hidden type once the body has resolved it.

## The future is not awaited (2026-12-29)

No box and no `await` is needed: a function that binds a future of itself and drops it fails in the C
compiler the same way (`initializing '__yo_t_… *' with an expression of incompatible type '…_fut_t'`).

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
mk :: (fn(s : &String, n : i32, io : Io) -> Impl(Future(usize)))({
  if(n > i32(0), {
    mut(t) := String.from("hello heap string");
    g := mk(&t, n - i32(1), io);
    t = String.from("other");
    println(&t);
  });
  io.async({ s }(_io : Io) => s.len())
});
main :: (fn(io : Io) -> unit)({
  s := String.from("outer heap string");
  println(io.await(mk(&s, i32(1), io)));
});
export(main);
```

`yo check` accepts it, as it should: the future captured a plain reference. It is the control that
`tests/origins/unsound/future-drop-reads-of-the-function-itself.yo` lacks, since a control there has to
compile and run. Add it as `future-drop-reads-of-the-function-itself-pos.yo` with the fix of this issue.

Added with the closing of this issue. The calls of the closure and the methods of an iterator in the own body are
`issues/2026-12-10-a-recursive-calls-impl-iterator-result-has-no-methods-in-the-functions-own-body.md`, which stays open.
