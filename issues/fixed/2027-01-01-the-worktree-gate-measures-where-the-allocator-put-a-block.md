# The worktree gate measures where the allocator put a block

**Severity:** S3 (a scheduled gate is red with nothing wrong; no program and no compiler is affected)

Found 2027-01-01 by the scheduled "Worktree gate": red twice on develop 8be9d38cb1 (run 53096182740).

```
worktree_gate: peak memory of check in KB: 583596 and 599944 (+2.80%)
worktree_gate: FAIL: peak memory of check in KB depends on the directory
```

Everything else in the run passed. It was red the same way on fdd4b49c4c (644,956 and 667,192 KB, +3.45%), and green on
d51c6650f5 (+0.00%) and 40736ddbe1 (+0.66%).

## Cause

No path is kept per node. The gate compared the peak resident memory, and that holds two things besides what the
compiler uses:

1. **Where a large block went.** mimalloc looks for a hole that is long enough, and takes fresh memory when there is
   none. Where the holes are depends on every allocation before, so also on the length of the path.
2. **The clock.** A hole goes back to the system some seconds after it was made. A slower machine has returned more
   of them when the peak comes.

Measured with a compiler of batch 1 of v0.2.99 on the tree of 8be9d38cb1, `check scripts/build-site.yo`, `YO_IMAGE=off`,
addresses not randomised, in a directory with a name of 24 letters and one of 78:

| mimalloc | 24 letters | 78 letters | |
| --- | --- | --- | --- |
| as it is, on a box three times slower than CI's | 559,412 KB | 565,956 KB | +1.2% |
| holes return four times later (`MIMALLOC_PURGE_DELAY=4000`) | 580,108 KB | 594,484 KB | +2.5% |
| holes never return (`-1`) | 580,388 KB | 597,088 KB | +2.9%, CI's step |
| holes return at once, no huge pages (`0`, `MIMALLOC_ALLOW_THP=0`) | 539,756 KB | 539,384 KB | -0.07% |

Under a debugger, with holes that never return, the requests for 512 KB or more are the same 333 sizes in the same order
in both directories. The resident memory at the same request differs by up to 29 MB, in both directions: at a request for
16 MB one process grows and the other fills a hole. The largest block is 18.9 MB, a table that grows. The instructions
differ by 0.0003%.

The head of batch 2 of v0.2.99 (63d656052b) has the same fault in its measure: in nine directories the peak is 570,412
to 583,752 KB, and 597,688 KB or more when holes stay. With holes that return at once it is 540,244 to 541,488 KB in
three.

## Fix

`scripts/bootstrap/worktree_gate.sh` sets `MIMALLOC_PURGE_DELAY=0` and `MIMALLOC_ALLOW_THP=0`, so the peak is the memory
in use. The limit stays at 1%. A tolerance of one step would have been 32 MB, in which a copy of the path for each of half
a million nodes fits.

The measure still sees a path that is kept: the compiler of v0.2.95, whose module keys held the directory, takes 550,936
and 554,084 KB (+0.57%) and 0.93% more instructions. That is below the limit, as it was before.

Two more things in the same files: the check of std ran twice, and a dispatched run of `worktree-gate.yml` tested develop
whatever branch it was given.
