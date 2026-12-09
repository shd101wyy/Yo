# The vs-libuv async bench does not compile since errors as values

**Severity:** S3 — a benchmark source rotted: `scripts/bench/async-vs-libuv/bench.yo` (the Yo side of `bench-vs-libuv.sh`'s Channel and timer rows, the AFA-9 gate's `bench-vs-libuv.sh` rows) fails `yo check` on develop. No compiler or std behaviour is wrong; the program was not ported when E-5 and the `std/net` result types landed, and no gate compiles it.

- Filed: 2026-12-09 (lane v87-afa8, while porting `scripts/bench/async-vs-libuv/std-vs-raw.yo` for AFA-8's std-vs-raw gate).
- Status: open. Its sibling `std-vs-raw.yo` had the same rot (`Exception` from `std/error`, deleted by E-5) and is fixed in the AFA-8 cold-operations PR, which also adds it and `scripts/bench/async-chain.yo` to `scripts/check-embedded-yo.sh`'s compile-only list so a rotted bench fails a gate.

## Reproducer

```bash
yo check scripts/bench/async-vs-libuv/bench.yo --std-path ./std
```

On develop `e76065f5b`, the first error:

```text
error[E0901]: use of moved value: `done` is moved inside the loop, and the next iteration uses it again. Move it only on a path that leaves the loop, or give it a new value before the iteration ends.
    --> scripts/bench/async-vs-libuv/bench.yo:123:32
```

Capturing a clone per iteration (`io.async({ left_i, done : done.clone() }(io : Io) => …)`) clears it and reaches the next:

```text
error[E0601]: Cannot unify incompatible types: "TcpListener" and "Result(TcpListener, IoError)"
    --> scripts/bench/async-vs-libuv/bench.yo:167:20
```

## Root cause

The bench is written against the throwing `std/net` API and copyable handles: `TcpListener.bind`, `accept`, `connect` and the stream reads now resolve to `Result(…, IoError)`, a `Channel` captured by a loop's closure is moved, and a `TcpStream` is move-only. No CI step compiles `scripts/bench/async-vs-libuv/`, so nothing noticed.

## Fix

Port the program (results matched or unwrapped with a panic, per-iteration clones, streams moved out of their lists) and add it to `compile_only_files` in `scripts/check-embedded-yo.sh`, which fails before and passes after.
