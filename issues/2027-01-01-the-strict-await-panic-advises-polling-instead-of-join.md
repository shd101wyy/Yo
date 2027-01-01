# The panic of `YO_ASYNC_STRICT=1` advises polling and blames combinators that are futures

**Severity:** S3 — a misleading diagnostic: the text sends the reader to a polling loop, and the right form, `io.await(h.join(io))`, is not in it.

Found 2027-01-01 by the docs sweep (ASYNC_AWAIT.md).

## Reproducer

```yo
{ yield_now } :: import("std/async/waker");
main :: (fn(io : Io) -> unit)({
  h := io.spawn(
    io.async((io : Io) => {
      k := io.spawn(
        io.async((io : Io) => {
          io.await(yield_now(io));
          i32(1)
        })
      );
      k.await().unwrap()
    })
  );
  _r := h.await();
});
export(main);
```

Run with `YO_ASYNC_STRICT=1`:

```text
panic: a blocking await ran inside an async task: an io.await in a non-io.async function, JoinHandle.await, or a std/async combinator (join_all/race/any/timeout) was called from a spawned or awaited task. That nests the event loop and can deadlock. Make the function an io.async future and await it; to race tasks from inside a task, poll is_finished() and await yield_now(io).
```

## Cause

`__yo_async_poll_step` in `src/codegen/async/runtime-core.yo`. `join_all`, `race`, `any` and `timeout` are futures, so
awaiting one in a task suspends it and never reaches this check.

## Fix

Name the two real causes (an `io.await` in a function that is not `io.async`, and `JoinHandle.await`) and the two repairs:
make the function return a future, and `io.await(h.join(io))` (`std/async`) for a handle.
