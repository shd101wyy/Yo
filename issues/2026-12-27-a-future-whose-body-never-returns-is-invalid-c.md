# A future whose body never returns is invalid C

**Severity:** S2: a right program passes `yo check` and its C does not compile.

Found 2026-12-27 while the outputs of futures at `Impl(Future(T))` slots were compared. v0.2.95's development tip at
f032039a79 and branch `v0296/async-bugs` give the same errors.

## Reproducer

```yo
main :: (fn(io : Io) -> unit)({
  f := io.async((_io : Io) => __yo_panic("x"));
  io.await(f);
});
export(main);
```

```text
error: field has incomplete type 'void'
   void result;
error: variable has incomplete type 'void'
   void __sync_await_result_163170 = __sync_future_163170->result;
```

A body that awaits first (`{ io.await(nop(io)); __yo_panic("x") }`) fails in the same way, and so does the future as an
argument, `hold(io.async((_io : Io) => __yo_panic("x")))` with `hold : fn(x : Impl(Future(i32))) -> i32`.

These are right: `(f : Impl(Future(i32))) = io.async((_io : Io) => __yo_panic("x"))`, which has the output of its
annotation, and a body `{ __yo_panic("x"); }`, whose output is `unit`.

## Cause

The output of the future is the never type, whose C type is `void`. The emitter (`src/codegen/exprs/async.yo`) gives a
future of output `unit` a dummy field `uint8_t result` and asks `is_unit_type` at each place that declares, writes or
reads the result; none of them asks for the never type.

The argument has a second question: the expected output `i32` of the parameter does not reach the body, as it does from
an annotation.

## What to write until then

State the output: annotate the binding, or end the body with a value of the type.
