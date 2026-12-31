# `--report` says nothing of a generic function that nothing instantiates

**Severity:** S3: the report has no row for the checks of such a function and the summary does not count them, so "N checks, M proved" reads as if they were not there. Nothing wrong is called proved.

**Found:** 2026-12-31, while issue #3021 (a count of what the report did not attempt) was checked. Seen with the compiler of v0.2.98's second batch.

## Reproducer

```yo
{ assert } :: import("std/assert");
same :: (fn(generic(T : Type), x : T, n : u32, ensures(r > u32(0))) -> (r : u32))({
  assert(n < u32(7), "small");
  n + u32(1)
});
plain :: (fn(n : u32) -> u32)(n + u32(1));
export(same, plain);
```

`yo check gen.yo --report`:

```text
gen.yo:6:33: plain: overflow: runs (no proof was found)
contracts: 1 check(s): 0 proved (set e3b0c442), 1 not proved; every check still runs
```

`same` has an `ensures`, an `assert` and an addition. Checked together with a file that calls it, its three checks have their rows and the
summary says 4. A library of generic functions checked alone is reported as having no checks.

## Root cause

The rows come from the lowered bodies, one for each instance (`_prove_kept_bodies`, `src/cli.yo`). A generic function without an instance
has only the trial of its definition, which is not lowered. The trial does arrive there, as an entry `Kept.Not` with the reason
`skipped: abstract trial`, but every such entry is set aside without a count. So is a body that the lowering does not know how to lower
(`unlowered: …`); in std there is none of those today (`YO_YIR=survey yo check ./std`). A generic function that has an instance leaves such an
entry too, and that one must not be counted.

## What a fix does

The summary ends with how many functions of the package were not looked at, by reason, when there are any (`PROOF_KERNEL.report-says-what-it-omits`,
v0.3.1). Proving the open body itself is a later step (PROOF_KERNEL §11.3, "Generic bodies"). Related:
[a clause that cannot run and that nothing calls](2026-12-24-a-requires-that-cannot-run-is-not-counted-when-nothing-calls-the-function.md),
[std's generic bodies that nothing instantiates](questions/2026-11-17-uninstantiated-std-generic-bodies-escape-every-std-gate.md).
