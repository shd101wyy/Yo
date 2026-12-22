# How to write an async stream by hand

A stream is a struct that implements the `Stream` trait. Its `next` takes the stream and an `Io` and
returns a FUTURE of `Option(item)`: `.Some(item)`, or `.None` when the stream is finished. The future is
an `io.async` block, and inside it `io.await(...)` waits for another future. A consumer reads a stream
with a written-out loop: `while(true, { match(io.await(s.next(io)), .Some(x) => { ... }, .None => { break; }); })`.
A function that makes a stream has the struct's type as its result type.

```yo
// Each item of a source stream, doubled.
Doubled :: struct(src : Count);
impl(
  Doubled,
  Stream(
    Item : i32,
    next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(i32))))(
      io.async({ self : &mut self.* }(io : Io) =>
        match(
          io.await(self.src.next(io)),
          .Some(v) => Option(i32).Some(v * i32(2)),
          .None => Option(i32).None
        )
      )
    )
  )
);
doubled :: (fn(src : Count) -> Doubled)(Doubled(src : src));
```

- All state that must survive between two `next` calls is a field of the struct. The `next` future reads
  and writes it through `self`, which the block captures as `{ self : &mut self.* }`; each call resumes from
  what the fields say.
- The block may wait as often as it needs: `io.await(sleep(ms, io))`, `io.await(other.next(io))`. A loop
  inside it may `return(...)` an item from the middle. Declare the block's own locals as usual.
- A struct that owns another stream or a buffer (a `String`, an `ArrayList`) holds it as a plain field.
  A value is moved whole: assign `self.field = value`, do not take a field out of a struct.
- A struct that holds a reference takes an origin parameter, as in `Pages :: (fn(comptime(p) : Origin) ->
  comptime(Type))(struct(client : &(Client, p), ...))`, with `impl(generic(p : Origin), Pages(p), Stream(...))`.
- A stream that has answered `.None` must answer `.None` for every later `next`.
- A stream whose items can fail has `Item : Result(T, E)`; a failure that ends the stream is the last
  item, and the struct must then answer `.None`.
- Use this style for functions 1 to 4. Function 5 is an ordinary `io.async` function in both styles.
