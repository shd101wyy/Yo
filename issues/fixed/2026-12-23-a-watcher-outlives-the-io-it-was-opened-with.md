# A `Watcher` outlives the `Io` it was opened with, and its drop reads freed memory

**Severity:** S1: a program whose own file has no `unsafe(...)` checks clean and is a heap use after free.

- **Status:** fixed in v0.2.94 by UA-B (VERDICTS-112, VERDICTS-133). An `Io` over state that can die comes only from `Io.from_raw`, whose contract is that the state outlives every copy of the value; the copy a `Watcher` keeps until its drop is one of them (`watch`'s doc says so). `Loop.io` takes `state : *Self`, so neither reproducer compiles without `unsafe(...)`, where that promise is made. Test: `tests/raw-pointer-handle-flow.test.yo` ("only from_raw builds an Io").
- **Found:** 2026-12-23, by the census of std types with a private raw pointer (VERDICTS-133, evidence item 2).
- **Who meets it:** only a program with a Yo-written `Io` whose state can die. The native `Io` that `main`, a `Thread` and a pool task receive names its thread's loop.

## Reproducers

`Loop` is `tests/fixtures/raw-pointer-handles.yo`'s: a Yo-written `Io` whose context and table live in two boxes.

```yo
{ Loop } :: import("./raw-pointer-handles.yo");
{ Path } :: import("std/path");
{ watch, WatchOptions } :: import("std/fs/watch");
{ println } :: import("std/fmt");
main :: (fn(io : Io) -> unit)({
  l := Loop.new(io);
  match(
    watch(Path.new("."), WatchOptions.defaults(), l.io()),
    .Ok(w) => {
      drop(l);
      println(`active: ${w.is_active()}`);
    },
    .Err(_) => println("no watch")
  );
});
export(main);
```

The published v0.2.91 and the VERDICTS-112 tree both accept it. AddressSanitizer: heap-use-after-free when `w` drops.

Storing the watcher past the loop has the same end:

```yo
mut(kept) := Option(Watcher).None;
{
  l := Loop.new(io);
  match(
    watch(Path.new("."), WatchOptions.defaults(), l.io()),
    .Ok(w) => {
      kept = .Some(w);
    },
    .Err(_) => ()
  );
};
```

v0.2.91 rejects this one ("carries a raw pointer in its representation"), because its flow rule judged every type with a private pointer. The rule judges `Allocator` and `Io` only since VERDICTS-133, and does not see an `Io` here.

## Root cause

`_WatcherState` (`std/fs/watch.yo`) keeps the `Io` as two raw words, `_io_ctx` and `_io_vtable`, and `_stop_watch`, which its `Drop` calls, rebuilds the `Io` from them. It holds words and not an `Io` because a struct that reaches `IoVTable` breaks `Stream.map` on `Watcher` (the 2026-11-25 issue). Even with an `Io` field, the flow rule judges stores and never a drop or an invalidation, so the first program stays accepted.

## Fix direction

When the 2026-11-25 issue is fixed, hold the `Io` itself: the store is judged again. The first program needs what VERDICTS-133 gives the end state: an `Io` over state that can die is built by `Io.from_raw`, inside the `unsafe(...)` of the code that owns the state (Generation B).
