# A future value is handled as a cell where its type is the declared result

**Severity:** S1 — valid programs fail to compile (the C compiler rejects the
emitted C). `tests/io/bufio.test.yo` and `tests/sys/socketpair.test.yo` went
red on develop `abce3de78`, under every C target: the epoll-forced corpus,
wasm32, the self-hosted tier-1 gate, the hollow sweep and ubuntu shard 1/4
(run 46877018751).

**Introduced by:** #2240 (AFA-2 of `plans/backlog/ALLOCATION_FREE_ASYNC.md`).

## What happened

AFA-2 makes an `io.async` future's value its captures (`<block>_fut_t`), and a
cell is made only when the future starts. A function returning such a future
returns the value. Two places still read the future's type as the declared
`Impl(Future(T, E))` result. That type is erased (`__yo_future_trait_*`, a cell
pointer) and is not the instance whose value the call returns.

1. **A trait default method calls a generic impl's method through `Self`.**
   This happens after the method was called directly (the minimal shape below;
   in the corpus, `Reader.read_to_end`'s `Self.read` on `BufReader(File)` after
   the test called `br.read` itself). The call in the default body is typed by
   the trait's declared result, and the evaluator gives it no resolution. Its
   temp was declared as the erased pointer, and the call was cast to it, which
   is valid only for a cell:

   ```text
   tests/io/.yo_selftest_batch_4231_2_0.bin.c:25489:107: error: operand of type '_file____home_temp_163977314053154155120_fut_t' (aka 'struct _file____home_temp_163977314053154155120_fut_t_struct') where arithmetic or pointer type is required
   ```

2. **A `timeout(...)` result is pending across a call that may unwind**
   (`select(timeout(f, d, io), g(io), io)` with a handler in scope). `timeout`
   is specialized per future (AFA-1), and `_evaluate_funcval_runtime_call`
   re-bridges the specialization's result to its block after the call's temp
   was attached. The temp's variable kept the first bridge's type, so the
   unwind path dropped the value as a cell:

   ```text
   tests/sys/.yo_selftest_batch_2709910_1_0.bin.c:15909:51: error: invalid operands to binary expression ('_file____home_temp_29340632104267683750_fut_t' (aka 'struct _file____home_temp_29340632104267683750_fut_t_struct') and 'void *')
   ```

Before AFA-2, both shapes were cell pointers: a cast between two of them
compiled, and so did a NULL-checked release. `_async_override_return_type`
also used to register the declared result to the instance's cell. AFA-2
dropped that registration because the declared result is shared by every
function of the signature and by every function-pointer slot.

## Reproducer

`tmp/fixme.yo`:

```yo
{ println } :: import("std/fmt");
{ yield_now } :: import("std/async/waker");

Counter :: trait(
  step : (fn(self : &Self, n : i32, io : Io) -> Impl(Future(i32, Io))),
  (twice : (fn(self : &Self, n : i32, io : Io) -> Impl(Future(i32, Io)))) ?=
    (
      (self, n, io) ->
        io.async({ self : &self.*, n, io }(e : Io) => {
          a := e.await(Self.step(self, n, io), e);
          e.await(Self.step(self, a, io), e)
        })
    )
);
Adder :: (fn(comptime(T) : Type) -> comptime(Type))(struct(k : T));
impl(
  generic(T : Type),
  Adder(T),
  Counter(
    step : (fn(self : &Self, n : i32, io : Io) -> Impl(Future(i32, Io)))(
      io.async({ n }(e : Io) => {
        e.await(yield_now(e), e);
        (n + i32(3))
      })
    )
  )
);
main :: (fn(io : Io) -> unit)({
  a := Adder(i32)(k : i32(3));
  s := io.await(a.step(i32(1), io), io);
  r := io.await(a.twice(i32(1), io), io);
  println(`s=${s} r=${r}`);
});
export(main);
```

`yo compile tmp/fixme.yo` fails in the C compiler, as in (1). The second shape
is the new test in `tests/async/combinators.test.yo`.

## Fix

- `_evaluate_funcval_runtime_call` (`src/evaluator/calls/function.yo`)
  re-attaches the call's temp after the specialization's re-bridge, so the
  temp's variable has the call's type.
- `_future_call_result_code` (`src/codegen/exprs/other-fn-call.yo`) handles a
  call result that initializes a place spelled as the erased interface. A
  callee that returns a future's value (`emitted_return_type_string`) has the
  value started there, as every slot that erases its future does. A callee that
  returns a cell is cast, as before. It replaces `_future_init_cast`: on the direct
  call path's temp, and on the method, recorded-method and `Dyn` method paths
  (temp and inline exit).

The first shape still allocates its cell at the call instead of at the await,
which is v0.2.82's cost. The evaluator does not resolve that call to the
impl's instance.

## Tests

- `tests/async-await.test.yo`: "Test a trait default awaits a generic impl's io.async method through Self".
- `tests/async/combinators.test.yo`: "A timeout result pending across a call that may unwind is dropped as a value".
