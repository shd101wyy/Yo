# The wasm root case fails in a checkout whose path names mimalloc

**Severity:** S3 — a CLI golden fails with "the wasm C names mimalloc" in a directory such as `yo-mimalloc-fix`; no
program is affected.

Found 2026-12-25 in a worktree of that kind.

## Reproducer

In a checkout whose path holds `mimalloc`: `scripts/cli-diff-test.sh global-allocator-per-target-root-on-wasm`.

## Root cause

`tests/cli-cases/global-allocator-per-target-root-on-wasm` searched the emitted C for the word `mimalloc`. The C carries
the paths of std's files in its comments and overflow messages, so the checkout's own path matched.

## Fix

The case searches for what a use of mimalloc emits: `mi_malloc` or the include of `mimalloc.h`.
