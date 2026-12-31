# A `OnceLock` of a `RefCell` is shared between threads: a data race from safe code

**Severity:** S1 — safe code, accepted by `yo check`, writes one `String` from two threads at once.

**Found:** 2026-12-29, by an independent test of the thread-safety rules. v0.2.93 accepts it too. **Status:** FIXED (v0.2.96).

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ OnceLock } :: import("std/sync/once");
{ RefCell } :: import("std/sync/refcell");
{ Thread } :: import("std/thread");
main :: (fn() -> unit)({
  l := Arc.new(OnceLock(RefCell(String)).new());
  _ := l.*.get_or_init(() => RefCell(String).new(String.from("a"))).with(s => s.len());
  m := Arc.clone(&l);
  t := Thread(unit).spawn({ m }(io : Io) => {
    for(i32(0) .. i32(1000), i => {
      match(
        m.*.get(),
        .Some(c) => {
          _ := c.replace(String.from("thread thread thread"));
        },
        .None => ()
      );
    });
  });
  for(i32(0) .. i32(1000), i => {
    match(
      l.*.get(),
      .Some(c) => {
        _ := c.replace(String.from("main main main main"));
      },
      .None => ()
    );
  });
  t.join();
});
export(main);
```

`yo check` passed; with `--sanitize address` the program reports a double free.

## Root cause

`std/sync/once.yo` declared `OnceLock(T)` `Sync` for `T <: Send`. `get` and `get_or_init` lend `&T` to every thread that holds the cell, so two threads read the same `T` at once. A `RefCell` is `Send` and not `Sync`: its borrow flag is a plain integer.

## Fix

`OnceLock(T)` is `Sync` for `T <: (Send, Sync)`, as Rust's `OnceLock<T>` is. It stays `Send` for `T <: Send`. `Arc` asks `Sync`, so the program above is E0602 at `Arc.new`. A value that is `Send` and not `Sync` goes in the cell inside a `Mutex`.

The other `unsafe(impl(..., Sync()))` lines of `std/` were read with this one: `Mutex`, the async `Mutex` and `Channel` hand `T` to one thread at a time, and `RwLock`, `Arc` and the collections ask `Sync` of what they lend.

Test: `tests/sync/once.test.yo`.
