# `io.spawn` of a recursive call inside its own function fails in clang

**Severity:** S2 — a program `yo check` accepts fails at the C compiler
(`initializing '__yo_t_…*' with an expression of incompatible type '…_fut_t'`);
no wrong code reaches a binary.

Found 2026-12-05 by the AFA-5 lane (v85-afa5) while boxing recursion: the
same root cause broke `BoxFuture.new(fib(n - 1, io))` inside `fib`.
Reproduced with a develop stage 1 (`aac437f56` plus AFA-5a).

## Reproducer

```yo
{ assert } :: import("std/assert");
tree :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => cond(
    (n == i32(0)) => i32(1),
    true => {
      h := io.spawn(tree(n - i32(1), io));
      match(h.await(io), .Some(v) => (v + i32(1)), .None => i32(0))
    }
  ))
);
main :: (fn(io : Io) -> unit)({
  assert(io.await(tree(i32(3), io)) == i32(4), "tree");
});
export(main);
```

```text
q8a.c:9483:33: error: initializing '__yo_t_8262228112350054471 *' (aka 'struct __yo_t_8262228112350054471_struct *') with an expression of incompatible type '_file____home_temp_156183753880233334020_fut_t' (aka 'struct _file____home_temp_156183753880233334020_fut_t_struct')
```

## Root cause

A call of a function whose body is still being evaluated (a recursion)
carries the function's declared result, `Impl(Future(i32))`, not the
`io.async` instance its body makes. `_generate_io_spawn` (and the box
builtin, `_generate_box_future_new`) read the operand's C type from that
type: the erased interface pointer, which names no future value, so no
constructor started the value and the value struct was stored as a cell
pointer. An await of the same call already read the callee's emitted result
type (`awaited_future_c_type_override`); the spawn and the box did not.

## Fix

`_start_operand_c_type` (`src/codegen/exprs/generation.yo`) reads the
operand's C type as an await does, so a spawn or a box of a recursive call
starts the instance's value with its constructor. Tests:
`tests/async/join-handle.test.yo` ("a task spawns a recursive call of its own
function") and `tests/async/box-future.test.yo` ("a boxed recursion, field,
function pointer and Dyn method").
