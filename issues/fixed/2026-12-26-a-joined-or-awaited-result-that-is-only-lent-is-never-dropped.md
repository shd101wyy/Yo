# The result of `handle.await()`, or of an `io.await` beside another one, is never dropped when it is only lent

**Severity:** S2 (a leak, and a `Drop` that does not run). On v0.2.94.

```yo
{ yield_now } :: import("std/async/waker");
{ println } :: import("std/fmt");
V :: struct(n : i32, s : Rc(i32));
impl(
  V,
  Drop(
    drop : (fn(self : &mut Self) -> unit)({
      v := self.n;
      println(`-${v}`);
    })
  )
);
mk :: (fn(n : i32) -> V)(V(n : n, s : Rc(i32).new(n)));
fmk :: (fn(n : i32, io : Io) -> Impl(Future(V)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    mk(n)
  })
);
later :: (fn(n : i32, io : Io) -> Impl(Future(i32)))(
  io.async((io : Io) => {
    io.await(yield_now(io));
    n
  })
);
see :: (fn(v : &V, n : i32) -> i32)(v.n + n);
main :: (fn(io : Io) -> unit)({
  io.await(
    io.async((io : Io) => {
      {
        h := io.spawn(fmk(i32(1), io));
        _a := h.await().is_some();
        println("joined");
      };
      {
        _a := see(&io.await(fmk(i32(2), io)), io.await(later(i32(1), io)));
        println("awaited");
      };
      {
        _a := see(&io.await(fmk(i32(4), io)), i32(1));
        println("alone");
      };
    })
  );
  {
    h := io.spawn(fmk(i32(3), io));
    _a := h.await().is_some();
    println("in main");
  };
  println("end");
});
export(main);
```

Values 1, 2 and 3 are never dropped; only `-4` is printed.

## Cause

The scope's end leaves out the drop of a temporary that has no C declaration.

- `JoinHandle.await` declares its result bare (`T t;`) and assigns it in the branches after it. The emitter's record of open scopes sees only
  declarations with a value, so the drop was left out, in a task and outside one.
- The result of an `io.await` that is needed after a later suspension is kept in a field of the frame, and its temporary was not
  declared at all. In the task's outermost block the end of the body drops it through its slot; in an inner block nothing did.

## Fix

`generate_join_handle_await` (`src/codegen/exprs/await.yo`) marks the temporary declared once its branches are closed.
`_bind_await_result_to_temp` (`src/codegen/async/state-machine.yo`) declares the temporary when it has a slot with a move flag. An operand that waits for a
later one is then read in that slot, as a call's result is, so its consumer empties the slot. Before, `take(io.await(f), io.await(g))`
copied it, and an abort after the call dropped it again
(`issues/fixed/2026-11-05-an-aborted-task-drops-a-temporary-s-slot-before-it-is-stored.md`).

Test: `tests/async/aborted-temporaries.test.yo`.
