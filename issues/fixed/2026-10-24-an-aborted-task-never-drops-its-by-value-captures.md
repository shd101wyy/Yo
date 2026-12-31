# An aborted task never drops its by-value captures

**Severity:** S2 — a spawned `io.async` task that owns a value through a by-value capture (`io.async({ v }(io : Io) => …)`) and is aborted while suspended never drops it: the value leaks and its `Drop` never runs. Since V3 a std resource moved into a task is such a value, so aborting a task that owns a `UnixListener`, `TcpStream` or `File` leaks the descriptor until the process exits.

**Status:** FIXED, found so on 2026-12-06 (lane v85-zsa, VERDICTS-79 row 14): the reproducer below leaks 236 bytes in 3 allocations on v0.2.78 and v0.2.79, and nothing on v0.2.80, v0.2.82, v0.2.83, v0.2.84 and the batch-1 union's stage 1. The fix is among v0.2.80's commits (cut 2026-11-26, `f9988b06a`); the one among them that changes when an aborted task's frame is released is `0d862baec` (#2077, an aborted task lingers until the operation its abort could not take back retires). Not bisected to the commit. What `tests/net/unix.test.yo` still leaks under the leak verdict is another issue, `issues/fixed/2026-10-22-an-aborted-accept-leaks-its-peer-address-buffers.md`: see the note at the end. A capture's drop at the abort is pinned by `tests/cli-cases/heap-failing-allocator-captured-by-an-aborted-task-runs-the-drop-check` and `tests/cli-cases/heap-fixed-buffer-aborted-task-runs-the-drop-check`.

**As filed, 2026-10-24:** open. Found 2026-10-24 by the leak-verdict run of `tests/net/unix.test.yo` ("aborting a task whose accept is pending releases it") on `feat/v3-std-cell-free-resources`, where the spawned server task now owns its listener. Reproduced without std resources on develop (`f271ed005` binary with develop's std), on the v0.2.68 seed and on the branch: the same 236-byte LeakSanitizer report on all three, so V3 only made it visible. That unix test already leaked on develop under the leak verdict (132 bytes in 2 allocations, `f271ed005`); on the branch it leaks 196 bytes in 3, the extra 64 being the listener state the task now owns. CI runs that test with `YO_TEST_LEAK_VERDICT=0`, so it stays green there.

## Reproducer

`issues/repros/2026-10-24-an-aborted-task-leaks-its-by-value-captures.yo`:

```yo
{ println } :: import("std/fmt");
{ yield } :: import("std/async");
V :: struct(b : Box(i32));
_task :: (fn(sink(v) : V, io : Io) -> Impl(Future(unit, Io)))(
  io.async({ v }(io : Io) => {
    io.await(yield(io), io);
    io.await(yield(io), io);
    io.await(yield(io), io);
    println(`${v.b.*}`);
  })
);
main :: (fn(io : Io) -> unit)({
  h := io.spawn(_task(V(b : box(i32(7))), io), io);
  io.await(yield(io), io);
  h.abort();
  _r := h.await(io);
  println("done");
});
export(main);
```

```text
$ yo compile repro.yo --sanitize address --allocator system -o repro && ./repro
==ERROR: LeakSanitizer: detected memory leaks
Indirect leak of 152 byte(s) in 1 object(s) allocated from: ...
Indirect leak of 64 byte(s) in 1 object(s) allocated from: ...
Indirect leak of 20 byte(s) in 1 object(s) allocated from: ...
SUMMARY: AddressSanitizer: 236 byte(s) leaked in 3 allocation(s).
```

Without the `h.abort()` the program prints `7` and `done` and leaks nothing. Since v0.2.80 the program prints `done` and leaks nothing with the abort too.

## Expected

Aborting a task drops what its state machine owns: its live locals (it does, `issues/fixed/abort-dispose-never-drops-string-option-and-value-struct-locals.md`) and its by-value captures, each once.

## Notes

- Not root-caused yet. The abort path (`FutureState.Aborted`, the abort-dispose emitted by `src/codegen/async/`) releases the task's live locals; the reproducer suggests the capture slots are not among what it releases.
- `tests/net/unix.test.yo`'s abort test is the leak-verdict regression run for the fix, with a direct test over the reproducer added to `tests/async_await.test.yo` under `pragma(Pragma.NeedsLeakVerdict)` (or the leak-verdict allowlist in `.github/workflows/leak-verdict.yml`).
- 2026-11-24, test 7 rehearsal on develop `964a9c2d6`: the leak is wider than the captures. A spawned `io.async`
  task with NO capture and no live local, aborted while suspended and then awaited, leaks the same two objects
  (152 and 64 bytes, "Indirect leak", 216 bytes in 2 allocations); without the `h.abort()` it leaks nothing. So the
  aborted task's state machine allocation itself is never released, and a capture (or a live `String` local: 320
  bytes in 3 allocations) leaks with it. Test 7's six leak-only programs are this issue: the audit corpus's
  `probes/async-effects/h01.yo`, `h01b.yo`, `h01c.yo` (a `select` loser owning a body local) and `h03.yo`, `h03b.yo`,
  `h03c.yo` (spawn, abort while suspended, a body local live). The reproducer's `box(i32(7))` is E0401 today; with
  `Box.new(i32(7))` it leaks 236 bytes in 3 allocations (168, 64 and 4 bytes).
- The second bullet's unix test is not this issue's regression run: its 132 bytes are the aborted `accept`'s own
  buffers (the note below). The 2026-11-24 note's `h01` shape leaks nothing today.

## Note 2026-12-06: what reproduces on v0.2.84 and on the batch-1 union

Lane v85-zsa (ZIG_STYLE_ALLOCATORS A1, VERDICTS-79 row 14), on the batch-1 union's stage 1 (`integ/v0285-b1`
`8341f8109`, built by the v0.2.84 seed) and, for the programs that need no module newer than v0.2.84, again with the
v0.2.84 binary and its bundled std. Every run: `--sanitize address --allocator system`, LeakSanitizer armed on both
(a control that leaks 100 bytes fails on both). The release binaries come from `~/.cache/yo/versions/`.

- **A by-value capture is dropped at the abort.** Three programs, on both binaries: the reproducer above with
  `Box.new(i32(7))` and `yield_now` (prints `done`, exits 0, no leak); a task with no capture and no live local,
  aborted on a yield (no leak: the 2026-11-24 note's `h01` shape); a capture whose `Drop` increments a module-level
  counter (the counter is 1 after the abort, and 1 without one). The title stopped describing the language at
  v0.2.80: v0.2.78 and v0.2.79 leak 236 bytes in 3 allocations on the reproducer, v0.2.77 244 in 3.
- **A registry handle captured by value is no exception.** `std/heap/failing`'s `FailingAllocator`, a module this
  branch adds, so on the union's stage 1 only. Captured by a task aborted on a yield: an `Allocator` value made
  before the spawn is stale afterwards (`allocation through a FailingAllocator that was dropped`), and with a block
  it placed still live the capture's drop runs the drop check (`FailingAllocator dropped while blocks placed in it
  are live (live blocks: 1, bytes: 20)`). Aborted on a pending `accept` instead of a yield: the same drop check
  panics; with nothing live, the allocator's record and its block are not in LeakSanitizer's report. A task-local
  `FixedBufferAllocator` aborted on a pending `accept` is dropped too: an `Allocator` value that left the task
  through a channel is stale afterwards, and with a sent block live the drop check panics. No freed frame with a
  live slot and no use-after-free was seen: nothing worse than a leak, so the condition VERDICTS-79 made S1 for A1
  does not occur with a captured owner either.
- **What `tests/net/unix.test.yo` still leaks is another issue.** 132 bytes in 2 allocations are the 128-byte
  peer-address buffer and the 4-byte length cell that `UnixListener.accept` takes from `malloc` and frees only after
  its await: `issues/fixed/2026-10-22-an-aborted-accept-leaks-its-peer-address-buffers.md` (S3, open), which has the root
  cause. It reproduces with no capture drop involved. A listener owned by the task, aborted on a yield, leaks
  nothing; aborted while its `accept` is pending it leaks the two blocks, on v0.2.84 and on the union's stage 1:

  ```yo
  { yield_now } :: import("std/async/waker");
  { UnixListener } :: import("std/net/unix");
  { Path } :: import("std/path");
  { remove_file } :: import("std/fs/dir");
  { temp_dir } :: import("std/env");
  main :: (fn(io : Io) -> unit)({
    path := Path.new(temp_dir().to_string() + `/yo_abort_accept.sock`.to_string());
    _ := io.await(remove_file(&path, io));
    listener := match(
      io.await(UnixListener.bind(&path, io)),
      .Ok(l) => l,
      .Err(_err) => return(())
    );
    h := io.spawn(
      io.async({ listener }(io : Io) => {
        _acc := io.await(listener.accept(io));
      })
    );
    io.await(yield_now(io));
    h.abort();
    _r := h.await(io);
  });
  export(main);
  ```

  ```text
  $ yo compile abort-accept.yo --sanitize address --allocator system -o repro && ./repro; echo $?
  Direct leak of 128 byte(s) in 1 object(s) allocated from: ...
  Direct leak of 4 byte(s) in 1 object(s) allocated from: ...
  SUMMARY: AddressSanitizer: 132 byte(s) leaked in 2 allocation(s).
  1
  ```

  On the union's stage 1, `tests/net/unix.test.yo` with the leak verdict on (`YO_TEST_LEAK_VERDICT` unset,
  `--allocator system`): 7 passed, 1 failed, "aborting a task whose accept is pending releases it", the same
  report.
- **VERDICTS-79 row 14 with a captured owner** is `tests/cli-cases/heap-failing-allocator-captured-by-an-aborted-task-runs-the-drop-check`
  (the abort on a yield); the pending-`accept` shape has no cli-case.
