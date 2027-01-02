# A signal handler may do what a signal context forbids

**Severity:** S1: `on_signal` needs no `unsafe`, its handler runs inside a real signal handler on POSIX, and a program without `unsafe` frees a text twice. S2 until a program showed it (2027-01-02).

**Status: OPEN**, for v0.3.1. What a handler may do is written in the doc of `on_signal` and in `CAPABILITIES.md`; nothing enforces it. Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

## Reproducer

```yo
{ println } :: import("std/fmt");
{ String } :: import("std/string");
{ on_signal } :: import("std/signal");
(mut(g_text) : String) = String.from("start of the text that is long enough for the heap");
(mut(g_hits) : usize) = usize(0);
handler :: (fn(data : *u8) -> unit)({
  _ := data;
  g_hits = (g_hits + usize(1));
  n := g_hits;
  g_text = `the handler writes the text number ${n}, also long enough for the heap`;
});
main :: (fn() -> unit)({
  _r := on_signal(.User1, handler);
  println("ready");
  mut(n) := usize(0);
  while(n < usize(30000000), n = (n + usize(1)), {
    g_text = `main writes the text number ${n}, also long enough for the heap`;
  });
  last := g_text.clone();
  println(last.len() > usize(0));
  h := g_hits;
  println(&h);
});
export(main);
```

`yo check` accepts it. Built with `--optimize 2` and sent `SIGUSR1` in a loop, it ends with an abort of the C library, in three runs of three with v0.2.99 and in three of three with the compiler of af7f3143c6 (v0.2.100's batch), on Linux x86-64:

```text
double free or corruption (fasttop)
```

The handler writes `g_text` while `main` is in the middle of writing it, and allocates while `main` allocates.

## What happens

`std/signal.on_signal(sig, handler)` installs `handler` behind a `sigaction` trampoline (`src/codegen/async/runtime-io-common.yo`). The module doc of `std/sys/signal` says that the handler must not allocate or take a lock, and that nothing enforces it. The handler may also read and write module variables while the program is in the middle of using them, which a closure for another thread is refused for (E0602).

Two earlier programs did not show it: a handler that builds strings while two threads allocate, and one that clones an `Rc` of a module variable while `main` does the same. In v0.2.99 `main` runs on a thread of its own, and the system hands the signal to the first thread, so the handler runs beside `main`. In v0.2.100 `main` runs on the first thread, and the handler interrupts it.

## What could change

Deliver on the event loop: the trampoline writes the signal's number to a pipe, and the loop calls the handler. `std/sys/signal` names this shape already. The handler is then ordinary code, and it could take a closure, which answers `issues/questions/stddoc-sys-signal-handler-data-always-null.md` too.
