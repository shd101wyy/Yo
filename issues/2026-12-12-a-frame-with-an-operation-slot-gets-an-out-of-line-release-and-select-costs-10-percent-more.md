# A frame with an operation slot gets an out-of-line release, and `select` costs 10% more

**Severity:** S3. This is performance only, with no wrong behaviour. A `select` of two operands that complete as they start costs 918 instructions per call where it cost 837 before AFA-8 Generation B (+9.7%), although its path waits on nothing.

- Filed: 2026-12-12 by lane v88-afa8b, while measuring AFA-8 Generation B (`v0288/afa8b`, `plans/backlog/ALLOCATION_FREE_ASYNC.md` §5, "AFA-8, measured").
- Status: open. Generation B still merges: its acceptance is cells (0 per `yield`, channel round trip, `Mutex.lock` iteration and `timeout`), and `yield`, `mutex` and `timeout` get cheaper.

## Reproducer

`scripts/bench/async-chain.yo` in mode `select`, compiled by the v0.2.87 compiler against develop's std, then against Generation B's std. Count with callgrind (or `perf stat -e instructions:u`):

```bash
yo compile scripts/bench/async-chain.yo --std-path <std> --optimize 2 -o /tmp/ac
for n in 0 20000; do BENCH_MODE=select BENCH_COUNT=$n valgrind --tool=callgrind --callgrind-out-file=/tmp/ac-$n.out /tmp/ac; done
```

Per iteration: 837 instructions with develop's std, 918 with Generation B's.

## Root cause

Generation B moves `ScopedJoinHandle.join`'s wait into the frame (`IO_future.join_wait`, an operation started in place), so the join's `io.async` frame gains an operation slot, `__yo_op`. The slot does three things that cost instructions even when the join does not wait:

- the frame is larger, and its initializer zeroes it (memset +7 instructions per iteration);
- its `_frame_release` ends with `__yo_io_op_slot_release(sm->__yo_op)`, the check that no operation is still referenced;
- with that check, clang stops inlining the join frame's `_frame_release` into `select`'s step function. The release becomes a call of its own: 60 instructions per iteration for the two joins, which develop's build did not have as a separate function. `select`'s step adds 14 instructions for the two calls.

Per-function callgrind counts per iteration (develop's std → Generation B's): the join frame's `_frame_release` 0 (inlined) → 60, `select`'s step 204 → 218, memset 43 → 50. Every other function is unchanged.

Checked: the emitted C of Generation B's build, with only the join frame's `_frame_release` marked `static inline __attribute__((always_inline))`, compiled with the same clang flags, costs 865 instructions per iteration. Inlining takes back 53 of the 81 instructions. The rest is the larger memset and the slot check.

## Fix

Emit a frame's `_frame_release` as `static inline` when the frame type is local to its translation unit and the release is called only from its parent's step and dispose functions. That is the case for an embedded child frame. Alternatively, make the slot check cheap enough that clang inlines the release again. For example, test the slot's count only when the frame has placed an operation, which is a bit the frame already knows at its await. Measure both on the `select` mode and on `check ./src` (instructions and binary size), because `src/` has many embedded frames.

Acceptance:
- `async-chain`'s `select` mode returns to ≤ 850 instructions per iteration with Generation B's std;
- the async suites and `tests/async/sm-protocol.test.yo` are unchanged;
- the `-D YO_ASYNC_STATS` counts are unchanged.
