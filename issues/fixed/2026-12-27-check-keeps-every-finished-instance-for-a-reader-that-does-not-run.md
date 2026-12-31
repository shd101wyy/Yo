# `yo check` keeps the id of every finished instance for a reader that does not run

**Severity:** S3: `yo check src/main.yo` held 107 MB (2.7%) that nothing read.

**Status:** FIXED 2026-12-27.

## Symptom

The memory gate of the develop battery (`scripts/bootstrap/memory_ratchet.sh`,
`check src/main.yo`) went from 3,657,188 kB at 56bf6195e8 to 3,806,204 kB at
a5bc929c8a (#2786), over the limit of 3,771,864 kB. `src` grew by 1.2%.

## Where the bytes are

Both compilers, CI's own stage-2 binaries, each on both trees, max RSS on one
Linux x86-64 box:

| | tree 56bf6195e8 | tree a5bc929c8a |
| --- | --- | --- |
| compiler 56bf6195e8 | 3,877,168 kB | 3,929,844 kB |
| compiler a5bc929c8a | 3,981,284 kB | 4,032,624 kB |

A third of the step is the new source, two thirds are the compiler. The live
heap at its peak, by allocation site, on the tree a5bc929c8a: 3,912 MB and
4,019 MB. One site has the whole difference, `create_specialized_function_inline`
with +106.9 MB in 39,004 blocks.

## Cause

`note_open_instance` (`src/evaluator/builtins/contracts.yo`) maps an instance to
the function it is minted from while its body is evaluated, because
`g_specialized_base` gets that pair only when the body is done. The entry was
never removed. The YIR builder is the only reader, and it does not run without
`YO_YIR`.

An instance's id spells the types it is made with. `check src/main.yo` makes
19,500 of them, 5.4 KB each on average.

A small program does not show it: `check std/http/index.yo` differs by 0.5 MB.

## Fix

`register_specialized_base` removes the open entry, and `open_instance_base_of`
answers from `g_specialized_base` for an instance that is done. The answers are
the same.

The guard is the memory gate itself, `check_src_main_max_rss_kb` in
`scripts/bootstrap/memory-ratchet.tsv`. The table's size is not visible to a
program, so there is no language test.
