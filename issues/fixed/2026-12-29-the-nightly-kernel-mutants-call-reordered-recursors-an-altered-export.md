# The nightly kernel mutants report a valid export as an accepted invalid one

**Severity:** S3 — the nightly `kernel-arena.yml` turns red for some seeds although the kernel is right, and its red means "an S1".
**Status:** fixed (2026-12-29)

## Found

`kernel-arena.yml`, run 52058387492 (2026-12-27, develop 7b716108), `scripts/kernel-mutants.py --seed 4 --count 5`:

```text
accepted: mutant 112 of good/other/nested-binder-index.ndjson, derived: line 260, inductive/recs: [{'all': [42], …
derived: 1 accepted
seed 4: 2713 mutants, 1 wrong
```

With the script before the fix, the same seed gives the same mutant again:

```bash
python3 -I scripts/kernel-mutants.py --bin <yo> --seed 4 --only nested-binder-index --keep <dir>
```

## What changed

One field: `inductive.recs` of the type `Reach`, by the kind of change called `swap`. Its two records, `Reach.rec_1` and
`Reach.rec`, changed places. Each record is the same as before, and no other line of the file differs.

## Why the kernel is right to accept it

The order of `recs` says nothing.

- **Lean's kernel never reads the field.** `environment::add_inductive` (`src/kernel/inductive.cpp`, Lean v4.38.0-rc1) takes the
  types and their constructors and derives the recursors itself (`declare_recursors`, `process_rec`).
- **Lean's replay compares by name.** `checkPostponedRecursors` (`src/Lean/Replay.lean`) looks each exported recursor up by its
  name in the environment the kernel made. There is no list to compare with.
- **The exporter has no order to keep.** `lean4export` collects the names in a `NameSet` (`Export.lean`, `recursorNames`), which
  is ordered by the hash of a name. Of the 22 blocks with several recursors in the pinned suite's valid exports, 8 have
  the order in which the kernel derives them, 5 the reverse and 9 another. In `nested-binder-index` the unaltered file has
  `rec_1` first, so the mutant is the one in the derived order. A kernel that asked for one order would refuse valid exports.

`declare_block` (`src/kernel/block.yo`) wants as many recursors as it derived and finds each derived one by its name, which is
unique. It compares the parameters, the type, the counts, `k` and every rule, and then adds the ones **it derived**, in its own
order. So the environment after the block does not depend on the order in the file.

## Whether something false follows

No; tried with the compiler of v0.2.96:

- Every order of the recursors of every such block in the valid exports up to 300 kB, the order in the file included: 44 files, all accepted, each with the
  report of the unaltered file.
- The same blocks with the names, the types or the rules of two recursors exchanged, in both orders: 122 files, all refused.
- A hand-made mutual block of `E` without a constructor and `U` with one, with its recursors in both orders and also one of
  them twice, with every choice of name, type and rules exchanged, and after it a "proof" of `∀ P : Prop, P` by `E.rec` at `U`'s
  element, or by `U.rec`: all refused. In both orders the honest block and a true theorem by `U.rec` are accepted.

## Cause

`scripts/kernel-mutants.py` calls every list in an inductive block something that follows from the declaration, order
included. For `recs` that is wrong. It takes a block with several recursors, a site that is drawn, and the change `swap`, so
most seeds do not meet it.

## Fix

`says_the_same` in the script compares `recs` without their order, and such a mutant is not made. The random numbers are drawn
as before, so a seed gives the same other mutants. `--self-test` (CI `tree-hygiene`) fails without it, and checks that the
constructors are still reordered and that recursors are still dropped, doubled and changed. The CLI case
`kernel-check-block-as-derived` holds the kernel's side: reordered recursors are accepted, exchanged names are refused.

Found on the way: `--keep` with a directory on another file system than the temporary one ended the script with
`OSError: [Errno 18] Invalid cross-device link` at the first wrong mutant. It moves the file with `shutil.move` now.
