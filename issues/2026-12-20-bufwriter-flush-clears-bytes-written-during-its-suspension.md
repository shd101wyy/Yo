# BufWriter's flush clears bytes another task wrote while it was suspended

**Severity:** S1 — data loss: two tasks sharing one `&BufWriter(W)` on one thread lose bytes that `write` answered `.Ok` for; `_flush_buf` awaits the inner `write_all` and then clears the WHOLE buffer, including what a `write` pushed during that suspension.

- Filed: 2026-12-20 by lane `v91-k1-census` (the K1-census ruling's task 9 probe, run on the lane's stage 1 built from `e0e08eaa70`); not fixed here.
- Reproduces on develop `de08004c15`'s std and on the lane's std (the `UnsafeCell` fix of `BufWriter`'s state does not touch it).

## Reproducer

`issues/repros/2026-12-20-bufwriter-flush-clears-bytes-written-during-its-suspension.yo`: an inner writer that
suspends twice (`yield_now`) before it takes the bytes, as a socket with a full send buffer does, and counts what
it is handed; one `BufWriter` with room for 64 bytes in an `Rc`; `write("abc")` (acknowledged, buffered); then a
task that flushes and a task that writes `"XYZ"`; then a final `flush`.

```bash
yo compile issues/repros/2026-12-20-bufwriter-flush-clears-bytes-written-during-its-suspension.yo -o bwrace && ./bwrace
```

Verbatim output (rc=134):

```text
write abc acknowledged: 1
write XYZ acknowledged: 1
flush answered: 1
buffered after the final flush: 0
the inner writer was handed 3 of the 6 acknowledged bytes
every byte a BufWriter acknowledged reaches its inner writer (at issues/repros/2026-12-20-bufwriter-flush-clears-bytes-written-during-its-suspension.yo:62:3)
```

## Root cause

`std/io/bufio.yo`, `BufWriter._flush_buf`:

```yo ignore
(unsafe(st.*._buf.len()) > usize(0)) => {
  try(io.await(self._inner.write_all(&unsafe(st.*._buf.*), io)));
  unsafe(st.*._buf.clear());
},
```

The slice handed to `write_all` is the buffer's length at the call (`"abc"`). While the inner writer is suspended,
the other task's `write` sees free space and pushes `"XYZ"` into the same buffer and returns `.Ok(3)` without
suspending. When `write_all` finishes it has delivered only `"abc"`, and `clear()` drops `"abcXYZ"`: three
acknowledged bytes never reach the inner writer, and nothing reports it. `BufReader._fill` has the twin shape (the
buffer is moved out of the state across the inner read and put back after it, so bytes another task's `read`
consumed or a second `_fill` filled in between are overwritten), not probed here.

`BufWriter` is `!Sync`, but that only keeps it off other threads: one thread's tasks interleave at every `await`
(the async model is single-threaded per thread, `AGENTS.md`), and `write`/`flush` take `self : &Self`, so the
sharing is accepted.

## Fix (not done here)

Either drain exactly what was delivered (remove the first `n` delivered bytes instead of clearing, and loop while the
buffer is non-empty), or make the writer refuse a second operation while one is in flight (a busy flag in the state:
`write` during a flush waits for it or flushes after it). The regression test is the reproducer's scenario as a
`tests/io/bufio.test.yo` case asserting all six bytes arrive; it fails today (the reproducer above is that test,
standalone) and lands with the fix.
