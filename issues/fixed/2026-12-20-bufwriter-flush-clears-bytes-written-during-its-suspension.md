# BufWriter's flush clears bytes another task wrote while it was suspended

**Severity:** S1 — data loss: two tasks sharing one `&BufWriter(W)` on one thread lose bytes that `write` answered `.Ok` for; `_flush_buf` awaits the inner `write_all` and then clears the WHOLE buffer, including what a `write` pushed during that suspension.

- Filed: 2026-12-20 by lane `v91-k1-census` (the K1-census ruling's task 9 probe, run on the lane's stage 1 built from `e0e08eaa70`); fixed in the same PR on the coordinator's ruling.
- Reproduced on develop `de08004c15`'s std and on the lane's std before the fix (the `UnsafeCell` fix of `BufWriter`'s state does not touch it).
- Status: fixed. `BufReader._fill` had the twin (two overlapping refills lose bytes); fixed in the same commit.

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
buffer is moved out of the state across the inner read and put back after it: a second task's `read` that finds
the buffer empty starts a second refill, which reads the NEXT bytes from the inner reader, and the first refill
then puts its buffer back over them — two reads sharing one `BufReader` lose the bytes the second refill read
beyond what its caller took).

`BufWriter` is `!Sync`, but that only keeps it off other threads: one thread's tasks interleave at every `await`
(the async model is single-threaded per thread, `AGENTS.md`), and `write`/`flush` take `self : &Self`, so the
sharing is accepted.

## Fix

`std/io/bufio.yo`, on the coordinator's requirement (no byte a `write` acknowledged with `.Ok` is lost or written
twice under any interleaving of `write` and `flush` across suspensions, two overlapping flushes included):

- `_flush_buf` delivers exactly the bytes buffered when it starts: it hands the inner writer the first `owed`
  bytes with `write` (not `write_all`), drains from the FRONT only the `n` bytes the inner writer took, and loops
  until the `owed` bytes are gone. Bytes a `write` appends during a suspension stay for the next flush. The slice
  stays valid across the suspension: a `write` appends only within the reserved capacity and only the flush
  drains.
- One flush at a time: the state has `_flushing` and a waiter list; a second flush parks (`Park`, woken by the
  first) and then flushes what is left, so a prefix in flight is never sent twice. A `_FlushGate` value clears
  the flag and wakes the waiters in its `Drop`, so a flush that returns early (`try`) or whose task is aborted
  releases it too.
- `BufReader` likewise: one refill at a time (`_filling`, waiters, `_FillGate`); a refill that waited for another
  serves what that one buffered before reading again, and `read`'s large-read bypass waits for a refill in
  flight, so a later read never takes bytes ahead of earlier ones.
- The waiter lists sit behind an `Rc(UnsafeCell(…))`: a `Waker` is a raw token, and held inline it made
  `BufReader(R)` a raw-pointer carrier that the provided `read_line` could no longer lend beside its `&mut`
  byte buffer (`Passing 'self' … to a call that can store it through 'bytes'`).

## Verification

`tests/io/bufio.test.yo` gains three cases, each failing before the fix (stage 1 `e0e08eaa70`, verbatim):

```text
✗ BufWriter: a write during a flush's suspension is delivered, not cleared
  every acknowledged byte reaches the inner writer, once (at tests/io/bufio.test.yo:416:3)
✗ BufWriter: two overlapping flushes deliver each byte once
  the prefix in flight is not sent twice (at tests/io/bufio.test.yo:439:3)
✗ BufReader: two reads that both refill deliver every byte once, in order
  the two reads got the first four bytes (at tests/io/bufio.test.yo:471:3)
```

After the fix the file passes 19/19 (under the runner's AddressSanitizer and leak verdict), `tests/io/async-traits.test.yo`
11/11, and the reproducer prints `the inner writer was handed 6 of the 6 acknowledged bytes` (rc=0).
