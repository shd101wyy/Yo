# The CLI harness takes the wrong `sed` on Windows when its probe fails once

**Severity:** S3: a red job without a fault of the compiler; only the harness is concerned.

- Filed: 2027-01-02, from the job `cli 4 (windows-arm64)` of run 53223112099 (`backend-llvm.yml`).
- Status: fixed. The cause is read from the script and fits what the job shows; the failing probe itself was not seen.

## What was seen

`lsp-debounced-didchange`, `lsp-lifecycle`, `lsp-position-encoding-utf16` and `lsp-workspace` differed in one run of `scripts/cli-diff-test.sh` and in no other of the same job, with the same compiler. Both sides of the printed difference read the same: only carriage returns differ. They are all the LSP cases of that shard, and no other case differed. Each passed the check of its raw frames (`framing=strict`), so the server had written `\r\n\r\n`.

## Cause

Cygwin's and MSYS's `sed` drops the `\r` of a line end unless it has `--binary`. The script asked at its start, through a pipe of four programs, whether `sed` knows the option, and took the plain `sed` when the pipe failed for any reason. Then the headers of every LSP frame lose their carriage returns in that run.

## Fix

Bash's own `$OSTYPE` decides; no program is started for it.
