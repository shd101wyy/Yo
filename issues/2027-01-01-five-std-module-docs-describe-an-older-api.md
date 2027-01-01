# The module docs of `std/sync/condvar`, `std/sys/timer`, `std/io`, `std/thread` and `std/async/stream` describe an older API

**Severity:** S3 — documentation: `yo context` and the std reference print advice that the code contradicts.

Found 2027-01-01 by the docs sweep, comparing the manual's concurrency pages with std.

- `std/sync/condvar`: the module doc calls the convention "known-wrong": `wait` takes a raw pointer that callers get from
  `Mutex._raw_handle_ptr()`. The public functions are `wait_with(&mutex)` and `wait_timeout_with(&mutex, limit)`, which take
  the `Mutex(T)`.
- `std/sys/timer`: the doc of `sleep` names one native timer per system (`IORING_OP_TIMEOUT`, a `timerfd`, `EVFILT_TIMER`).
  A sleep is an entry in a per-thread timer heap on Linux and macOS. It also says that a future which is made and never
  awaited holds the loop open; a cold future starts nothing. The module doc says that there is no cancellation; dropping or
  aborting the awaiting task cancels the timer.
- `std/io`: the module doc says that `dyn(Box.new(r))` as `Dyn(Read)` is E0909. The declaration of such a `Dyn` method is E0632
  for every trait method that returns `Impl(Future(T))`.
- `std/thread`: the doc of `spawn_blocking` stands above the private helper `_take_blocking_result`, so `yo doc` and
  `yo context` show only the helper's last paragraph for `spawn_blocking` ("Each call specializes it at its own `T`").
- `std/async/stream`: the example in "Implementing it" writes the capture `{ &mut self }`. `self` is a reference there, so it is
  E0926; the spelling is `{ self : &mut self.* }`.

## Fix

Rewrite the five passages; no code changes. For `spawn_blocking`, move the helper above the doc comment.
