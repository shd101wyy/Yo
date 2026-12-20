# The evaluator's work follows the checkout's path: `check src/main.yo` costs about 0.09% more instructions per character, and the count differs between directories of one length

**Severity:** S3 — a performance observation and a measurement hazard. With one tree and one compiler
binary, `check src/main.yo` does more work the longer the checkout's path is, and the work ratchet's
count also differs between directories whose paths have the same length. Two counts are comparable
only when they were taken in one directory.

Found 2026-12-19 by the v0.2.91 coordinator, subtracting one lane's evaluator work ratchet count
from another's when the two had been taken in different directories (the `v0291/s6a` and
`v0291/closures` heads: a 1.25% difference was reported as the second lane's own cost). Nothing is
built for it; the recommendations below are for `plans/backlog/EVALUATOR_PERFORMANCE.md` and the
ratchet.

## Measurement

One tree (`v0291/closures` at `cd575ab751`, `git archive`: the tracked files, no `yo-out`), laid out
in several directories. The compiler binary is a stage-2 build of that tree: its stage 1's
`compile src/main.yo --optimize 2 --emit-c` output, compiled `clang -O2 -I scripts/bootstrap/libc_mimalloc`
so that it imports `malloc` dynamically and the counter sees the calls. `scripts/bootstrap/eval_work_ratchet.sh`
runs from each directory with `REPEAT=1`: `check src/main.yo --std-path ./std` under `setarch -R`,
`instructions:u` of the whole process tree.

**The directory of the checked tree.** Two binaries from the same stage 1 (`yo-p40s`), each emitted in
a different directory:

| the binary was emitted in | the checked tree's path, characters | allocation calls | `instructions:u` |
| ------------------------- | ---------------------------------- | ---------------- | ---------------- |
| `v91-closures` (43)       | 43                                 | 2,019,791,107    | 4,042,130,392,576 |
| `coord-rb91/cl-cd575ab751` (55) | 43                           | 2,019,791,107    | 4,042,092,535,795 |
| `coord-rb91/cl-cd575ab751` (55) | 55                           | 2,019,855,409    | 4,085,452,437,201 |
| `v91-closures` (43)       | 55                                 | 2,019,855,409    | 4,085,460,308,608 |
| `v91-closures` (43)       | 67                                 | 2,020,045,491    | 4,123,442,283,131 |

- One directory, two binaries: 37.9 M and 7.9 M instructions apart (0.0009% and 0.0002%), the
  allocation counts equal. The tree path a compiler carries for its own modules (it appears as
  `file://…` literals in its emitted C) does not move the count.
- One binary, a longer path: 43 → 55 characters adds 43.34 G instructions (3.61 G a character, 0.090%
  of the baseline row); 55 → 67 adds 37.99 G (3.17 G, 0.079%). Against the baseline row
  (`check_src_main_instructions_u`, 4,027,478,199,186): +0.363% at 43 characters, +1.440% at 55,
  +2.383% at 67.

**The letters of the path.** One binary, one tree, three directories of 43 characters whose names
differ only in their letters (`~/Workspace/Yo-wt/pk/` followed by the name):

| name                         | allocation calls | `instructions:u` |
| ---------------------------- | ---------------- | ---------------- |
| `aaaaaaaaa`                  | 2,019,791,107    | 4,042,130,392,576 |
| `bbbbbbbbb`                  | 2,019,755,727    | 4,041,284,352,973 |
| `ccccccccc`                  | 2,019,758,326    | 4,037,075,611,143 |

Up to 5.05 G instructions (0.125%) and 35 k allocation calls apart at one length. The closures lane's
own run of the same binary in its worktree `~/Workspace/Yo-wt/v91-closures` (43 characters too)
counted 4,051,086,977,425 and 2,018,209,169: 0.222% more instructions and 1.58 M fewer calls than
`aaaaaaaaa`. That worktree is not an archive copy (it holds a `yo-out/`; the copies get none from a
run), so those two runs differ by more than a directory name.

The `check` output of every run is the same modulo the path.

**A repeat.** Five of the directories were measured twice with the same binary, 50 minutes apart
(the first pass in two batches, the second the reproducer). In one directory the allocation calls are
equal to the call and the instructions to 1.1 M (0.00003%); between directories of one length they
differ by up to 5.05 G. So the count is a stable function of the directory's string, and two counts
from one directory compare exactly.

## Cause

Measured: the count is a function of the directory's string, its length and its letters. Located:
nothing yet; this section is reading the source, not profiling.

- A module's identity is a string: the entry module's path as typed, a demand-loaded module's cache
  key `file://<absolute path>` (`AGENTS.md`, "Common pitfalls"). Every key of every module of a tree
  carries the checkout's path as its prefix. The keys are taken apart again with `replace`: on develop
  `f806fa1d6a` the literal `"file://"` has 36 sites in 16 files of `src/`: seven each in `src/cli.yo`
  and `src/module-manager.yo`, four in `src/check-watch.yo`, three each in `src/utils.yo` and
  `src/evaluator/exprs/import.yo`, and one or two in each of eleven others (the emitter, the
  diagnostics, the LSP, the build runner, …).
- The length effect is what string work on those keys costs: hashing, comparing and copying scale
  with the key. A profile of this check on another tree the same day (the `v0291/cells-u0` head) had
  `__memcmp` at 6.2% of the samples.
- The letter effect cannot be string work: at one length every string operation costs the same. A
  count of allocation calls that changes with the letters means the ORDER of some work changes with
  them, and the letters can change only a hash. So some table keyed by module paths is iterated or
  probed in an order that follows the hashes of its keys, and the work done (memo hits,
  specializations) follows that order. Which table and which pass: not located.

Not measured: what the prefix costs in total. If the per-character figure holds down to an empty
prefix, 43 characters are 136–155 G instructions, 3.4–3.8% of `check src/main.yo`.

## Reproducer

`issues/repros/2026-12-19-checkout-path-work.sh <repo> <commit> <yo binary> <alloc_count.so> <work dir>`
lays one tree out in five directories and runs the ratchet from each, in parallel (one core and about
3 GB each; 15–20 minutes with the compiler as the tree). Measured 2026-12-19 with `<work dir>` =
`~/Workspace/Yo-wt/pk` (so 43, 55 and 67 characters), the tree and the binary above:

```text
c43  43 chars  rc=0  allocation calls 2019758326  instructions:u 4037076586451
a43  43 chars  rc=0  allocation calls 2019791107  instructions:u 4042131375102
b43  43 chars  rc=0  allocation calls 2019755727  instructions:u 4041285287145
a67  67 chars  rc=1  allocation calls 2020045491  instructions:u 4123443331725
a55  55 chars  rc=0  allocation calls 2019855409  instructions:u 4085461364866
```

## Workaround

- An A/B is exact when both of its legs run in one directory (repeats agree to 0.00003%). The lanes'
  own worktrees serve.
- To compare a count with the baseline, measure in the baseline's own directory
  (`scripts/bootstrap/memory-ratchet.tsv` names it), or accept about ±0.25%.
- Never subtract one lane's count from another's, and never compare two counts without their
  directories.

## Recommendation

1. An `EVALUATOR_PERFORMANCE` item: give a module an identity that does not carry the path — an
   integer interned when the module is loaded, the path kept for loading and diagnostics — or at
   least take the checkout's prefix out of the keys. The ceiling is the prefix's cost: 3.4–3.8% of
   `check src/main.yo` at the baseline's path length, until a profile says otherwise.
2. Find the order that follows the hashes and make it follow the tree (insertion order, or sorted).
   The count would then be a function of the tree alone, and a 0.1% regression would be visible.
3. The ratchet: print the directory beside every count, and say that counts compare within one
   directory; better, measure from a copy of the tree at one fixed path, so that the instruction
   baseline stops belonging to a checkout path.
