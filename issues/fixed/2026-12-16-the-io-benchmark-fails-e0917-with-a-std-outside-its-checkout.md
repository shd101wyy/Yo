# The I/O benchmark fails E0917 with a std outside its checkout

**Severity:** S3 — `scripts/bench-vs-libuv.sh` stops before its first round when `YO_STD` names a std that is not the checkout's own `./std` (a base std to compare against, a release bundle's std): `scripts/bench/io-bench.yo` writes nine locals declared without `mut`. Benchmark tooling only; no compiler or std behaviour is wrong.

**Status:** FIXED on `v0291/afa9-gen-b` (found by the AFA-9 Generation B lane, whose "before" arm ran the benchmark against the base std).

## Reproducer

```sh
mkdir -p tmp/io-bench-copy && cp scripts/bench/io-bench.yo tmp/io-bench-copy/
yo check tmp/io-bench-copy/io-bench.yo --std-path ./std
# or, as the lane hit it, the benchmark with another std:
YO=yo YO_STD=<another checkout>/std bash scripts/bench-vs-libuv.sh
```

```text
error[E0917]: Cannot assign to `bad`: it is a binding declared without `mut`, so it is immutable.
   --> scripts/bench/io-bench.yo:48:11
   |
48 |           bad = (bad + i32(1));
   |           ^^^
help: declare it `mut(bad) := ...` (or `(mut(bad) : T) = ...`, `.Some(mut(bad))` in a pattern, `{ a, mut(bad) }` in a destructuring)
```

## Root cause

Decision 47's rule for locals (E0917) still exempts the trees not yet swept, keyed on the std root: `<std>/../src/`, `<std>/../scripts/`, `<std>/../build.yo` (`is_global_mut_rule_exempt`, `src/evaluator/memory-safety.yo`). `io-bench.yo` was never swept, so it checks only while the std in use is the sibling of its `scripts/`. `bench-vs-libuv.sh` documents `YO_STD=<std-dir>` as any std, and with any other one the script is judged like user code and fails at its first unmarked write. The exemption itself is as designed; the script was the bug.

## Fix

`yo fix` (with a std outside the checkout) wrote the nine `mut(...)` markers it computes: `bad`, `i` (twice), `fds`, `k`, `hs`, `data`, `j`, `dir`.

## Test

`tests/cli-cases/check-the-io-benchmark-outside-the-repository-scripts` copies the script into the case's sandbox, outside every exempt tree, and checks it: rc=1 with the error above before the fix, rc=0 after.
