# Erasing a proved check takes code with it that a name in the check runs

**Severity:** S1 — with `--proved-checks erase` a program prints other numbers than with `keep`. No release has the option
open.

Found on 2027-01-01 by the third reader of the prover, in a branch of v0.2.100. Fixed there.

```yo ignore
{ TICK } :: c_include("\"tick.h\"", TICK : u32); // #define TICK (tick()), which counts
(thread_local(lazy) : u32) = first_use();
ticks :: (fn(n : u32, ensures((TICK >= u32(0)) && (r == n))) -> (r : u32))(n);
uses :: (fn(n : u32, ensures((lazy >= u32(0)) && (r == n))) -> (r : u32))(n);
```

Both clauses are proved. With `keep` the program of `tests/cli-cases/compile-erases-proved-checks/fixture/unseen.yo` prints
`tick 2, the initializer ran 1 time(s)`, with `erase` it printed `tick 1, the initializer ran 0 time(s)`. A clause that loads
an atomic went in the same way, and with it the acquire that C makes of the load.

## Cause

What a statement does in C and YIR does not show was asked by the generator alone (`_runs_unseen`). `Ranges.holds` and
`_Asker.always`, which decide whether a check's statements may go, looked at writes, moves, drops and calls, and let every
other kind of statement pass: a `copy` of such a name was one.

## Fix

`runs_unseen` is in `src/yir/unseen.yo`, and the generator and the erasure both ask it. The erasure has one list of the kinds
of statements, `leaves_no_trace` (`src/yir/erase.yo`), with no default, so a new kind has to be put into it. The value that the check itself
reads is asked about too. Also new in the list: an aggregate that is a block of an allocator, and a node that was not lowered,
keep the check.

Tests: `tests/internal/prove-erase.test.yo` on `tests/yir/erase/unseen.yo` (nine of its ten `stays_` clauses were erased
before), and the CLI case `compile-erases-proved-checks`.
