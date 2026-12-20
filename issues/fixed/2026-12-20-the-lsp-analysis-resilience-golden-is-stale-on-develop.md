# The `lsp-analysis-resilience` CLI golden is stale on develop: the completion list gained `Chunks` and `Windows`

**Severity:** S3 — `scripts/cli-diff-test.sh` reports one GOLDEN-DIFF on develop `1a2776f72a` and on every branch based on it; the language server's answer is right and the recorded one is old.

- Filed: 2026-12-20 (lane loop-clauses-impl, from the whole-suite `cli-diff` run on the branch of [`VERDICTS-123`](../../plans/verdicts/VERDICTS-123-loop-clauses-in-the-head.md) rebased onto `1a2776f72a`; the branch does not touch this case or `std/`).
- Status: **fixed** on develop by #2570 (`04138a375e`, 2026-12-20 06:19), filed there as a `fix(develop)` before this branch merged develop; the record stays because the finding and its cause were made here.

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

#2570 read the diff, then re-recorded the case with develop's own CI-built stage 1 (run 50528759392's `yo-stage1`): line 20 differs only in the `Content-Length` of the next frame (15033 -> 15223); line 22 is the completion list — `Chunks` and `Windows` added, nothing removed, no recorded item changed, and four traits (`Deref`, `DerefMut`, `Iterator`, `IntoIterator`) moved earlier, because the list follows the env frames' binding order, a demand order under lazy top-level bindings. The same fix re-ordered two docs pages whose paragraph had been pasted inside a `yo` fence (`DATA_TYPES.md`, both languages), the other failure of that battery.

## Verification

`YO_SELF_BIN=<that stage 1> bash scripts/cli-diff-test.sh lsp-analysis-resilience` — `PASS 1 GOLDEN-DIFF 0 FRAMING 0` on the fix's head; develop's tree after the squash equals the merge tree recorded before it (`52bdb5d2b072`).
