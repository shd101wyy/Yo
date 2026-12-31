# The cli case `test-tlsf-report-sees-an-arc-mutex-cycle` records a byte count that is Linux's

**Severity:** S3 — a golden that cannot pass on macOS: the case's kept output holds the size of the leaked blocks,
and a leaked block is 8 bytes larger there. CI scores the cli cases on Linux only, so nothing is red; a local run of the suite
on a Mac reports one GOLDEN-DIFF that says nothing about the change under test.

**Found:** 2026-12-25 by the `ir-spine` lane, scoring the cli suite with a Mac build of `v0294/entry-module-summaries`.

## Reproducer

On macOS (aarch64), with a compiler built from develop `996e1a06e8` plus a change that touches neither heaps nor
`Arc`:

```text
$ YO_SELF_BIN=<built yo> scripts/cli-diff-test.sh test-tlsf-report-sees-an-arc-mutex-cycle -v
── GOLDEN-DIFF  test-tlsf-report-sees-an-arc-mutex-cycle  (rc=0; stdout)
    stdout diff (golden < / run >):
      1c1
      < live at exit: 2 blocks / 128 bytes
      ---
      > live at exit: 2 blocks / 144 bytes
```

## Root cause

Not traced to the field. The case's `opts` keeps `live at exit: [0-9]+ blocks / [0-9]+ bytes`. The two leaked
blocks are the nodes of the `Arc(Mutex(…))` cycle; the count of blocks is the same on both systems and each block
is 8 bytes larger on macOS, so the size of a node depends on the platform (the lock it holds is the first thing to
look at).

## Way out

Keep the block count alone (`live at exit: [0-9]+ blocks`), which is what the case is about, and record again.
