# A recursive await through a local passes `check` and emits C that does not compile

**Severity:** S2 — an unboxed recursion whose future is bound to a local before it is awaited is not E0936: `yo check` accepts it and `yo compile` fails in the C compiler.

**Found by:** ALLOCATION_FREE_ASYNC AFA-7, while deleting the cell fallback for cycles: a cycle the evaluator misses is one codegen must not meet.

## Reproducer

```yo
{ println } :: import("std/fmt");
fib :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async({ n }(io : Io) => cond(
    (n < i32(2)) => n,
    true => {
      f := fib(n - i32(1), io);
      io.await(f) + i32(1)
    }
  ))
);
main :: (fn(io : Io) -> unit)({
  println(io.await(fib(i32(5), io)));
});
export(main);
```

The mutual form (`pong` binds `g := ping(n, io)` and awaits `g`; `ping` awaits `pong(...)`) fails the same way.

## Error

On the v0.2.85 release and on a stage 1 of E-5b (`yo-e5b-2`), `yo check` reports nothing, and:

```
p4.c:10303:36: error: assigning to '__yo_t_8262228112350054471 *' (aka 'struct __yo_t_8262228112350054471_struct *') from incompatible type '_file____home_temp_102029732789375630480_fut_t' (aka 'struct _file____home_temp_102029732789375630480_fut_t_struct')
yo: error: compile: C compiler failed (exit 1) on p4.c
```

## Root cause

- The await graph (`src/evaluator/async/await-analysis.yo`) resolves an await's operand to an `io.async` instance through its type, or, for a call made while the callee's body is still being evaluated (a recursion), through the callee (`_await_operand_callee`).
- An atom operand has no callee, and during the recursion its type is the callee's unresolved declared result. So the edge was lost, no cycle was found, and E0936 did not fire.
- Codegen then met a future whose C type is the erased interface pointer and whose value is the instance's capture struct: the cell path assigned one to the other.

## Fix

A local bound from a call to a future-typed value records that call (`await_graph_note_binding`, from `initialization-assignment.yo`). An await of the local stands for that call (`_await_local_call`, `src/evaluator/calls/function.yo`): its callee names the edge, so E0936 reports the cycle, at the call the local is bound from, with the repair there: `f := BoxFuture.new(fib(n - i32(1), io))`. Boxing the local where it is awaited instead (`io.await(BoxFuture.new(f))`) still fails in C: `issues/fixed/2026-12-08-a-local-bound-to-a-recursive-call-has-the-erased-c-type.md`.

Tests:

- `tests/cli-cases/check-an-unboxed-await-cycle-through-a-local-is-rejected` (E0936 for the mutual form, and its help).
- `tests/async/box-future.test.yo`: "a boxed recursion, field, function pointer and Dyn method" runs `_fib_local`, the recursion through locals, boxed where each local is bound.
