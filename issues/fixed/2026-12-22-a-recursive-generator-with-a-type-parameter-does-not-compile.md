# A recursive generator function with a type parameter does not compile

**Severity:** S1: an internal compiler error (E1301), or C that does not compile, on valid input. `yo check` accepts both.
**Status:** FIXED 2026-12-25 on `v0295/recursive-generic-gen`.

Found 2026-12-22 by lane v92-gen-instance-key; the same on develop at `7d40b75293` and after the instance-key fix.
The same functions without the type parameter work (`tests/generators.test.yo`).

## Reproducers

```yo
{ println } :: import("std/fmt");
walk :: (fn(generic(U : Type), t : U, n : i32) -> Impl(Iterator(Item := usize)))(
  gen({ n, t }() => {
    yield(size_of(U));
    if(n > i32(0), {
      for(Box.new(walk(t, n - i32(1))), v => {
        yield(v);
      });
    });
  })
);
main :: (fn() -> unit)({
  for(walk(u8(1), i32(1)), v => println(`${v}`));
});
export(main);
```

```text
error[E1301]: internal compiler error: a generator's next on a type whose frame was not laid out
```

With `comptime(U) : Type` in place of `generic(U : Type), t : U`, and the call `walk(U, n - i32(1))`:

```text
error: incompatible pointer to integer conversion passing 'int32_t *' (aka 'int *') to parameter of type 'int32_t' (aka 'int')
```

Expected: `1` twice from each.

## What works

A recursion at another instance: `down(comptime(N) : usize, …)` that calls `down(usize(9), true)`
(`tests/generic-suspendable-instances.test.yo`).

## Root cause

A call of a generic function is evaluated at a specialization, and while the specialization's body is being evaluated a
call at the same instance is a forward reference to it: `specialized_body_type` has no answer yet. The call kept the
type that the bridge in `_evaluate_funcval_runtime_call` (`src/evaluator/calls/function.yo`) had read before, from the
last evaluation of the *generic* function's body, its trial at the definition. That evaluation made a generator of its
own, which no body completes: its frame is never laid out (E1301), or a cast is emitted to another function's frame (the
invalid C). `recursive_gen_result` did not correct it, because it knows a pending body by the function's id and the
result slot's, and both differ in a specialization.

The same hole took a generic coroutine, two generic generators that call each other, and a generic `io.async` function
that awaits `BoxFuture.new` of itself (invalid C each time).

## Fix

A pending `gen` or `coro` body records the instance it ends (`_PendingGen.instance`, `src/evaluator/builtins/gen.yo`).
A call whose specialization is still being evaluated (`specialization_is_pending`, `src/evaluator/calls/helper.yo`) has
the type of that instance's pending body (`recursive_instance_result`), and the function's declared result where no such
body is pending, as a function without a type parameter has.

Two more causes stood behind the other forms: a recursion past a `comptime` parameter
(`issues/fixed/2026-12-26-a-recursion-past-a-comptime-parameter-lends-its-arguments-at-the-wrong-slots.md`), and a method
that calls itself
(`issues/fixed/2026-11-29-a-generic-trait-impl-method-that-calls-itself-emits-an-undeclared-c-function.md`). For a future,
the emitter read the started task's type from the callee's body, which such a call does not carry; it reads the emitted
function's (`awaited_future_c_type_override`, `src/codegen/functions/declarations.yo`).

Regression test: `tests/generic-recursive-suspendables.test.yo`.
