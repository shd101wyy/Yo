# How to write an async generator

`gen({ caps }(io : Io) => body)` makes a stream from straight-line code that may wait. Its one parameter
is an `Io`, and it is the body's only way to wait: `io.await(...)` waits for another future, and the
body keeps its locals across the wait. The body runs until a `yield(v)`, which hands `v` to the consumer
and pauses there; the consumer's next `next` continues after it. When the body ends, the stream is
finished. A consumer reads it with a written-out loop: `while(true, { match(io.await(s.next(io)),
.Some(x) => { ... }, .None => { break; }); })`. A function that makes one has the result type
`Impl(Stream(Item := T))`.

```yo ignore
// Each item of a source stream, doubled.
doubled :: (fn(src : Count) -> Impl(Stream(Item := i32)))(
  gen({ src }(io : Io) => {
    mut(s) := src;
    while(true, {
      match(
        io.await(s.next(io)),
        .Some(v) => {
          yield(v * i32(2));
        },
        .None => {
          break;
        }
      );
    });
  })
);
```

- The capture list names what the body uses from outside: `gen({ src, n }(io : Io) => ...)`. A reference
  parameter is captured by name; an owned parameter (a `String`, an `ArrayList`, a stream) moves into the
  generator. Captures are read-only: to step a captured stream, move it into a local first,
  `mut(s) := src;`, then call `s.next(io)`.
- The body may wait as often as it needs: `io.await(sleep(ms, io))`, `io.await(other.next(io))`. A loop
  inside it may `yield(v)` from the middle. Locals of the body keep their values across a `yield`.
- `yield(v)` is written directly in the `gen` body, inside its `while`, `cond` and `match`; not inside
  another closure. A borrow of the body's own locals may be live across an `io.await`, not across a `yield`.
- A stream whose items can fail has `Item := Result(T, E)`; `try(r)` on a `Result` in the body yields its
  `.Err` as the last item and ends the stream. A body that ends is finished for good.
- Use this style for functions 1 to 4. Function 5 is an ordinary `io.async` function in both styles.
