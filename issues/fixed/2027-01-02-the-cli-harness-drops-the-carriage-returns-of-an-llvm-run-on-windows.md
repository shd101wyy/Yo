# The CLI harness drops the carriage returns of an LLVM run on Windows

**Severity:** S3: red jobs without a fault of the compiler; only the harness is concerned.

- Filed: 2027-01-02, from the `cli` jobs of run 53223112099 (`backend-llvm.yml`) on Windows x64 and arm64.
- Status: fixed.

## What was seen

In all 12 `cli` shards every `lsp-*` case, and hardly another one, differed between `YO_BACKEND=c` and `YO_BACKEND=auto`. Both sides of the printed difference read the same: only carriage returns differ. Each case passed the check of its raw frames (`framing=strict`), so the server had written `\r\n\r\n`.

## Cause

`scripts/cli-diff-test.sh` leaves the lines that count the functions of an LLVM build out of the comparison, with `grep -v`. The `grep` of MSYS, as its `sed`, drops the `\r` of a line end, so the headers of every LSP frame lost theirs. Until LLVM became the default the filter ran whenever `YO_BACKEND` was set, `c` included, and both runs of `scripts/cli-backends-agree.sh` lost them alike. Since then it does not run for `c`.

Measured on both chips (run 53237296198, GNU grep 3.12 of Git for Windows): an answer of `yo lsp` has 28 carriage returns, none of them
is left after `grep -v`, all 28 after the filter below.

A first reading blamed the script's question whether `sed` knows `--binary`. That was wrong: a failed question would not hit each shard in its second run alone. `$OSTYPE` answers it now all the same.

## Fix

The filter is a line of perl in byte mode, as the other steps that handle the frames are.
