# `yo kernel check` holds the whole export in memory, and reads it a byte at a time

**Severity:** S3 — a file of Mathlib's size (6.7 GB) takes as much memory for its text as for its terms, and together they do not fit a 16 GB machine safely

**Status:** fixed in v0.2.98. Found 2026-12-30 by the early trial of step K3
([`KERNEL_LEAN_CORE_TRIAL.md`](../../plans/backlog/KERNEL_LEAN_CORE_TRIAL.md)).

`run_kernel` (`src/kernel-command.yo`) calls `read_file_sync` (`src/manifest.yo`) and hands the bytes to
`check_export`, which walks them once from the first line to the last. Nothing looks back.

- **Memory.** The text stays until the end. For `Init` it is 397 MB of a peak of 848 MB.
- **Time.** `read_file_sync` reads blocks of 4096 bytes and pushes each byte into the list. That is about 43 instructions
  for a byte: the same 700,000 lines cost 42.3 G instructions when 361 MB of other lines follow them in the file, and
  26.8 G when they stand alone. For `Init` it is about 5% of the check.
- **A pipe.** The exporter's output cannot be checked while it is written, so the file has to be on the disk as well.

## Reproduce

```sh
leanexport Init > init.ndjson     # Lean 4.38.0-rc1
/usr/bin/time -v yo kernel check init.ndjson
```

## The fix

`Stream` (`src/kernel/driver.yo`) takes the bytes in blocks and gives `Reader.line` one line at a time. It keeps the
last block and the start of a line that has no end yet. There is no limit on the length of a line. `run_kernel` reads blocks
of 256 KB straight into the list, and `-` for the file name is standard input. `check_export` still takes a whole text; both
run the same code for a line. A file that ends inside a line is refused as before.

Tests: `tests/internal/kernel-check.test.yo` (the same export in blocks of every size, and cut at every byte), `tests/cli-cases/kernel-check-stdin`.
