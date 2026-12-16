# Task

Write five functions in Yo. Each of the first four returns a `Stream` that is LAZY in design (it
produces one item per `next`, suspending where the work waits; it does not collect the result in a list
first). The fifth is an ordinary async function.

1. `ticks(n : i32, period : u64)`: the numbers 0 to `n - 1` as `i32`, one per `next`. Before each item the
   stream waits `period` milliseconds (`sleep(period, io)`). After the last item it ends; `n` may be 0.
2. `pages(client : &Client)`: the rows of a paged API, as `Result(i32, HttpError)` items. Fetch the page at
   cursor 0 with `fetch_page(client, cursor, io)`, yield each of its rows as `.Ok(row)`, and go on to the
   next cursor while the page says `more`. A fetch that fails ends the sequence: its `.Err(e)` is the last
   item. Fetch a page only when the stream is asked for an item the earlier pages did not hold.
3. `frames(r : ChunkReader)`: the frames of a byte stream that arrives in chunks. A frame is the bytes
   before a newline (byte 10), without it, as a `String`; it may span several chunks, a chunk may hold
   several frames, and an empty frame (two newlines in a row) is an item too. If the input does not end
   with a newline, the bytes after the last one are a final frame. `ChunkReader` is itself a `Stream` of
   chunks (as `String`s); step it with `next`.
4. `alternate(a : Count, b : Count)`: a stream that steps two source streams in turn: `a`'s first item,
   `b`'s first, `a`'s second, `b`'s second, and so on. It ends at the first `.None` either source
   answers, and does not step the other source after that.
5. `until_idle(n : i32, period : u64, idle_ms : u64, io : Io)`: returns a future (`Impl(Future(Report))`)
   that reads your `ticks(n, period)` stream with a deadline on every `next` (`timeout`, in
   `Duration.from_millis(i64(idle_ms))`). It counts the items; it stops when the stream ends
   (`Report(count : c, ended : true)`) or when a `next` does not answer within `idle_ms`
   (`Report(count : c, ended : false)`); it does not step the stream again after a timeout.

The file starts with this head (keep it):

```yo
{ println } :: import("std/fmt");
{ ArrayList } :: import("std/collections/array-list");
{ String } :: import("std/string");
{ Stream } :: import("std/async/stream");
{ timeout, TimeoutError } :: import("std/async");
{ yield_now } :: import("std/async/waker");
{ sleep } :: import("std/sys/timer");
{ Duration } :: import("std/time/duration");

// A source stream, hand-written as std's are: `Count(cur : a, end : b)` yields a, a+1, ..., b-1, suspending once
// before each item.
Count :: struct(cur : i32, end : i32);
impl(
  Count,
  Stream(
    Item : i32,
    next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(i32))))(
      io.async({ self : &mut self.* }(io : Io) => {
        io.await(yield_now(io));
        cond(
          (self.cur >= self.end) => Option(i32).None,
          true => {
            v := self.cur;
            self.cur = (self.cur + i32(1));
            Option(i32).Some(v)
          }
        )
      })
    )
  )
);

// A paged API: `Client(pages, fail_at)` has `pages` pages of three rows each; page `p` holds the
// rows `10 * p + 1`, `10 * p + 2`, `10 * p + 3`. `fetch_page` suspends once, then answers the page
// at `cursor`; the page at `fail_at` (-1: none) fails with `HttpError(503)`.
HttpError :: struct(code : i32);
Page :: struct(rows : ArrayList(i32), more : bool);
Client :: struct(pages : i32, fail_at : i32);
fetch_page :: (fn(client : &Client, cursor : i32, io : Io) -> Impl(Future(Result(Page, HttpError))))(
  io.async({ client, cursor }(io : Io) => {
    io.await(yield_now(io));
    cond(
      (cursor == client.fail_at) => Result(Page, HttpError).Err(HttpError(code : i32(503))),
      true => {
        mut(rows) := ArrayList(i32).new();
        for([i32(1), i32(2), i32(3)], k => rows.push((cursor * i32(10)) + k));
        Result(Page, HttpError).Ok(Page(rows : rows, more : ((cursor + i32(1)) < client.pages)))
      }
    )
  })
);

// An async reader of bytes, as a `Stream` of chunks (as `String`s): each `next` suspends once, then
// answers the next chunk, or `.None` when the input is over. Chunk boundaries fall anywhere.
ChunkReader :: struct(chunks : ArrayList(String), at : usize);
impl(
  ChunkReader,
  Stream(
    Item : String,
    next : (fn(self : &mut Self, io : Io) -> Impl(Future(Option(String))))(
      io.async({ self : &mut self.* }(io : Io) => {
        io.await(yield_now(io));
        cond(
          (self.at >= self.chunks.len()) => Option(String).None,
          true => {
            c := self.chunks(self.at).clone();
            self.at = (self.at + usize(1));
            Option(String).Some(c)
          }
        )
      })
    )
  )
);

// The outcome of `until_idle`: the items seen, and whether the stream ended (false: it went idle).
Report :: struct(count : i32, ended : bool);

// ---- your code ----
```

A harness is appended after your code. It calls your functions like this, so their results must work in
these positions:

```yo ignore
mut(s) := ticks(i32(5), u64(1));            // s : a Stream of i32
mut(s) := pages(&client);                   // s : a Stream of Result(i32, HttpError)
mut(s) := frames(reader);                   // reader : ChunkReader, moved in; s : a Stream of String
mut(s) := alternate(a, b);                  // a, b : Count, moved in; s : a Stream of i32
r := io.await(until_idle(i32(6), u64(1), u64(2000), io));   // r.count, r.ended
// every stream is read with the written-out loop:
while(true, {
  match(io.await(s.next(io)), .Some(item) => { ... }, .None => { break; });
});
```

Rules of this exercise:

- Write ONLY the head and your code to the output file (no `main`; the harness has it).
- Do not run `yo check`, `yo compile`, `yo test`, `yo fmt` or any other command on your file, and do
  not read any file on disk. The only commands you may run are `yo context` (the language guide; read
  it first, Yo is not like any language you know) and `yo context <query>` lookups.
- Safe-mode Yo rejects `.unwrap()`; use `match`.
- When done, reply with one line: the path you wrote.
