# The `lsp-analysis-resilience` CLI golden is stale on develop: the completion list gained `Chunks` and `Windows`

**Severity:** S3 — `scripts/cli-diff-test.sh` reports one GOLDEN-DIFF on develop `1a2776f72a` and on every branch based on it; the language server's answer is right and the recorded one is old.

- Filed: 2026-12-20 (lane loop-clauses-impl, from the whole-suite `cli-diff` run on the branch of [`VERDICTS-123`](../plans/verdicts/VERDICTS-123-loop-clauses-in-the-head.md) rebased onto `1a2776f72a`; the branch does not touch this case or `std/`).
- Status: open.

## Symptom

```text
$ YO_SELF_BIN=yo-out/x86_64-unknown-linux-gnu/bin/yo bash scripts/cli-diff-test.sh lsp-analysis-resilience
── GOLDEN-DIFF  lsp-analysis-resilience  (rc=0; stdout)
      20c20        (the Content-Length of the next frame: 15033 recorded, 15223 in the run)
      22c22        (the completion answer, id 9: 193 labels recorded, 195 in the run)
PASS 0  GOLDEN-DIFF 1
```

The two labels only the run has are `Chunks` and `Windows`. The same suite on the same branch before the rebase (develop `e23841df09`) passed this case (PASS 684, GOLDEN-DIFF 0).

## Root cause

`1a2776f72a` added `Chunks` and `Windows` to `std/prelude.yo` (the borrowing `[T]` iterators) and re-recorded `lsp-completion`, `lsp-import-members` and `lsp-member-definition`, whose answers list prelude names. `lsp-analysis-resilience` asks for a completion in its request 9 too, and its golden was not re-recorded.

## Fix

Read the diff, then `YO_SELF_BIN=<tree binary> bash scripts/cli-diff-test.sh --record lsp-analysis-resilience`.
