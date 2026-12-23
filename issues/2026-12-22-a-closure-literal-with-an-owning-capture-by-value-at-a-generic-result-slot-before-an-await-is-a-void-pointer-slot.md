# A closure literal that owns a capture, passed by value to a callee generic in the result, before an `await` in a later operand, gets a `void *` task slot

**Severity:** S2 — a program `yo check` accepts does not compile: the C compiler rejects the task's slot.

Found 2026-12-22 by lane `v92-reflend-spill`, on v0.2.91.

## Reproducer

```yo
{ yield_now } :: import("std/async/waker");
{ println } :: import("std/fmt");
{ String } :: import("std/string");
call :: (fn(generic(R : Type), f : Impl(Fn(x : i32) -> R), k : i32) -> R)(f(k));
later :: (fn(io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    i32(1)
  })
);
main :: (fn(io : Io) -> unit)({
  f := io.async((io : Io) => {
    s := String.from("abc");
    n := call({ t : s.clone() }(x) => (usize(x) + t.len()), io.await(later(io)));
    println(&n);
    println(&s);
  });
  io.await(f);
});
export(main);
```

```text
error: assigning to 'void *' from incompatible type '__yo_t_9782152811802376850' (aka 'struct __yo_t_9782152811802376850_struct')
  sm->var__file____home_temp_… = _file____home_temp_…;
```

A callee whose slot spells the result (`f : Impl(Fn(x : i32) -> usize)`) is right, and so are a literal with nothing to drop and the literal lent by `&` or `&mut`.

## Cause

The literal's owning temp has a slot in the task struct, which `emit_async_block_struct_definition` (`src/codegen/exprs/async.yo`) types from the captured variable's type. That type is the abstract `Impl(Fn(x : i32) -> R)` of the callee's slot, spelled `void*`, not the capture struct the temp's C local is declared with. `attach_temp_variable_to_expr` (`src/evaluator/utils.yo`) picks the capture struct when the literal is evaluated; where the abstract type replaces it was not traced.

The other slots of the same kind, `sm->__yo_seq_<id>`, are typed by the capture struct (`operand_hold_type`).
