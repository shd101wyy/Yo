# `yo doc` fails with `file or directory not found` when git is not on `PATH`

**Severity:** S3: `yo doc` writes nothing on a machine without git, and the error names neither git nor a fix. Nothing it does needs git.

**Found:** 2026-12-22, while fixing GitHub issue #2619 (the same spawn error, in the dependency commands).

## Reproducer

```bash
mkdir nogit && cd nogit
printf '//! A module.\n/// One.\none :: (fn() -> i32)(i32(1));\nexport(one);\n' > lib.yo
env PATH=/nonexistent "$(command -v yo)" doc lib.yo -o out
```

```text
Finding .yo source files...
Found 1 file
Generating documentation...
yo: error: file or directory not found
```

Exit code 1, and no `out/`.

## Root cause

`detect_git_version` (`src/doc-command.yo`) asks git for a version to print. Its helper `_run_git` returned `.None` for a git that ran and failed, but passed the error of a git that could not be started on with `try`. Its own comment lists "no git" among the cases that fall back to the next source.

## Fix

`_run_git` returns `.None` for a failed spawn too, as `_git_version` in `src/build-runner.yo` already did.

## Test

`tests/cli-cases/doc-git-missing`: failed with the output above before the fix.
