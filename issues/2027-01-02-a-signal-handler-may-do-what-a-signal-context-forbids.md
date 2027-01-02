# A signal handler may do what a signal context forbids

**Severity:** S2: `on_signal` needs no `unsafe`, and its handler runs inside a real signal handler on POSIX. Found by reading. Two programs that tried to show a crash did not show one.

**Status: OPEN**, for v0.3.1. What a handler may do is written in the doc of `on_signal` and in `CAPABILITIES.md`; nothing enforces it. Found 2027-01-02 in the audit of std's safe functions over `unsafe` bodies.

`std/signal.on_signal(sig, handler)` installs `handler` behind a `sigaction` trampoline (`src/codegen/async/runtime-io-common.yo`). The module doc of `std/sys/signal` says that the handler must not allocate or take a lock, and that nothing enforces it. The handler may also read and write module variables while the program is in the middle of using them, which a closure for another thread is refused for (E0602).

What was run: a handler that builds strings while two threads allocate, and a handler that clones an `Rc` of a module variable while `main` does the same, each with thousands of `SIGUSR1`. Both ended with the right answer. The program's `main` runs on a thread of its own, and the system hands a signal to the first thread, which only waits. Nothing promises that.

## What could change

Deliver on the event loop: the trampoline writes the signal's number to a pipe, and the loop calls the handler. `std/sys/signal` names this shape already. The handler is then ordinary code, and it could take a closure, which answers `issues/questions/stddoc-sys-signal-handler-data-always-null.md` too.
