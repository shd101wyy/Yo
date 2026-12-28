# A future whose body never returns is invalid C

**Status:** fixed (v0.2.96)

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

A body that awaits first (`{ io.await(nop(io)); __yo_panic("x") }`) fails in the same way.

A body `{ __yo_panic("x"); }`, whose output is `unit`, is right.

## Cause

The output of the future is the never type, whose C type is `void`. The emitter (`src/codegen/exprs/async.yo`) gives a
future of output `unit` a dummy field `uint8_t result` and asks `is_unit_type` at each place that declares, writes or
reads the result; none of them asks for the never type.

## Fix

Every place of the emitter that declares, writes or reads the result of a future asks `is_valueless_type`
(`src/types/guards.yo`): `unit` or `never`. Test: `tests/async/never-output.test.yo`.

The same body where another output is expected had two more faults:

- `(f : Impl(Future(i32))) = io.async((_io : Io) => panic("x"))` was invalid C: the closure's C function returns `void`,
  and the future stored its call as an `i32`. It stores a result only when that function returns one (`stores_result`).
- the same literal at an `Impl(Future(String))` parameter that is awaited was E0601, `"never"` against `"String"`.
  `never` has no value and names no type variable, so it unifies with any type (`src/evaluator/types/synthesizer.yo`).

A value that holds a `never` is open:
[`a-payload-of-type-never-is-invalid-c`](../2026-12-27-a-payload-of-type-never-is-invalid-c.md).
