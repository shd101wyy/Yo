# A closure literal that owns a capture, passed by value to a callee generic in the result, before an `await` in a later operand, gets a `void *` task slot

**Fixed** 2026-12-23 (v0.2.93).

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

`_capture_argument_temp` (`src/evaluator/shared/suspension-analysis.yo`) captures the temp an argument's value is held in when a later argument suspends, and passes the argument's recorded type as the slot's. For a closure literal at a slot generic in its result that type stays the abstract `Impl(Fn(x : i32) -> R)`, spelled `void*`, while the temp itself is declared with the capture struct (`attach_temp_variable_to_expr`, `src/evaluator/utils.yo`).

## Fix

The slot takes the capture struct where the temp does: a literal whose capture struct has a drop.

## Tests

`tests/ref-of-ref.test.yo`, "a closure literal by value, before an await in a later operand": two rows, the result inferred and with a drop of its own.
