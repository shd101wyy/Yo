# The test of git's messages expects the path as git was given it

**Severity:** S3 (a compiler-internal test fails on Windows alone; the compiler is right)

## Reproducer

`yo test ./tests/internal/fetch.test.yo --parallel 1 --std-path ./std` on Windows (run 52999748175, both chips, 2026-12-31, through C and through LLVM):

```text
  ✗ git_command: git's messages are not translated
    fatal: 'C:/Program Files/Git/nonexistent/owner/repo.git' does not appear to be a git repository (at tests/internal/fetch.test.yo:231:7)
```

## Root cause

Git for Windows puts its own directory before a path that starts with `/`. What the test is for, a message in English, holds.

## Fix

The test accepts a directory before the path.

The second failure of this file, `a symbolic link in a tree is an error`, is a fault of the runtime: `issues/fixed/2027-01-01-read-dir-on-windows-calls-a-link-a-file-or-a-directory.md`.

The file is its own regression test: it failed on Windows before. `backend-llvm.yml` runs `tests/internal` there (part `internal`); no other workflow does.
