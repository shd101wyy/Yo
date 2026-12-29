# The kernel mutant script times out on an export that gets its verdict in 16 minutes

**Severity:** S3 — a seed can turn the nightly `kernel-arena.yml` red, or a run on a slow machine, although the kernel answers.
**Status:** fixed (2026-12-29)

## Found

By the seeds 1 to 12, run for
`issues/fixed/2026-12-29-the-nightly-kernel-mutants-call-reordered-recursors-an-altered-export.md`, with the compiler of v0.2.96:

```text
timeout: mutant 340 of good/perf/unfold-before-literal-fallback.ndjson, any: line 959, str/pre: 15 -> 14
seed 6: 2717 mutants, 1 wrong
```

## Cause

Line 959 is the name `Nat.add`, and the mutant calls it `refl.add`. No constant gets a meaning from its name, so the function is
now an ordinary definition and the kernel unfolds it for sums that it otherwise computes in one step. That is right, and
it ends: 897 s of user time, 16 min 13 s in all, and the verdict is `accepted`, which an `any` mutant may get (the file
is the same but for the name of a definition). The unaltered export takes 48 s on the same machine. The script waited 600 s.

## Fix

`TIMEOUT` is 3,600 s. The kernel's own limits (`MAX_STEPS`, `MAX_TERMS`) still end a longer check as "not judged". A check that
hangs is still found, within the 180 minutes that the nightly job has.
