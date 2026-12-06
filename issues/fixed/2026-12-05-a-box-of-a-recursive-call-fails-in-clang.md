# `BoxFuture.new` of a recursive call inside its own function fails in the C compiler

**Severity:** S2 — a program `yo check` accepts fails at the C compiler
(`operand of type '…_fut_t' where arithmetic or pointer type is required`);
no wrong code reaches a binary.

Found 2026-12-05 by the AFA-5 lane (v85-afa5) while boxing recursion. It is
the box half of the root cause of
[`2026-12-05-an-io-async-body-that-spawns-its-own-functions-future-emits-c-that-does-not-compile.md`](2026-12-05-an-io-async-body-that-spawns-its-own-functions-future-emits-c-that-does-not-compile.md):
AFA-6 found the spawn half the same day, and its fix reached
`_generate_io_spawn` only. Reproduced on the AFA-5b stage 1 before the fix
(`5e8c29ebf`), with clang.

## Reproducer

```yo
{ assert } :: import("std/assert");
fib :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => cond(
    (n < i32(2)) => n,
    true => (io.await(BoxFuture(i32).new(fib(n - i32(1), io))) + i32(1))
  ))
);
main :: (fn(io : Io) -> unit)({
  assert(io.await(fib(i32(3), io)) == i32(3), "fib");
});
export(main);
```

```text
q12.c:9627:65: error: operand of type '_file____home_temp_123242055071861425950_fut_t' (aka 'struct _file____home_temp_123242055071861425950_fut_t_struct') where arithmetic or pointer type is required
 9627 |     sm->__yo_await_slot = (void*)(((__yo_t_8262228112350054471*)_file____home_temp_1537100993406004780));
      |                                                                 ^~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
yo: error: compile: C compiler failed (exit 1) on q12.c
```

## Root cause

A call of a function whose body is still being evaluated (a recursion)
carries the function's declared result, `Impl(Future(i32))`, not the
`io.async` instance its body makes. `_generate_box_future_new` read the
operand's C type from that type: the erased interface pointer `__yo_t_…*`,
which names no future value. So the value's constructor was never called and
the value struct was cast to the pointer. An await of the same call already
read the callee's emitted result type (`awaited_future_c_type_override`).

## Fix

`_start_operand_c_type` (`src/codegen/exprs/generation.yo`) reads the
operand's C type as an await does, and `_generate_box_future_new` and
`_generate_io_spawn` share it. Test: `tests/async/box-future.test.yo`, "a
boxed recursion, field, function pointer and Dyn method".
