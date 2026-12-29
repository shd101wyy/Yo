# The kernel mutant script calls a slow check of an altered speed test an error

**Severity:** S3 — a seed can turn the nightly `kernel-arena.yml` red, or a run on a slow machine, although the kernel answers.
**Status:** fixed (2026-12-29)

## Found

By the seeds 1 to 12, run for
`issues/fixed/2026-12-29-the-nightly-kernel-mutants-call-reordered-recursors-an-altered-export.md`, with the compiler of v0.2.96
on a loaded machine:

```text
timeout: mutant 340 of good/perf/unfold-before-literal-fallback.ndjson, any: line 959, str/pre: 15 -> 14
seed 6: 2717 mutants, 1 wrong
```

## Cause

Line 959 is the name `Nat.add`, and the mutant calls it `refl.add`. No constant gets a meaning from its name, so the function is
now an ordinary definition, and the kernel unfolds it for sums that it otherwise computes in one step. That is right, and
it ends: the verdict is `accepted`, after 897 s of user time and with 16.9 GB at its peak. An `any` mutant may be accepted:
here only a definition has another name. The unaltered export takes 48 s on the same machine. The script waits 600 s.

The exports under `good/perf/` are quick only by the kernel's short cuts, and an `any` mutant can turn one off. How long the
check then takes says nothing about the kernel. Waiting longer is no fix: this check needs more memory than a CI runner has.

## Fix

`is_wrong` in the script: a timeout of an `any` mutant under `good/perf/` is printed and counted and is not an error. A crash there
is one, and so is a timeout of any other mutant. What is lost: a real hang that only an altered number in a speed test
shows is a line in the log and no red run. `--self-test` checks these cases.
