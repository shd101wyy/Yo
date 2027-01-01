# `yo fix --module-names` and `--spec-baseline` do not take a share path

**Severity:** S3 (two modes of one command, for a project on a network share; map the share to a drive)

## Reproducer

Read from the code, not run: `yo fix \\server\share\app --module-names`, or `yo fix .` with such a working directory.

## Root cause

`_resolve_for_match` (`src/cli.yo`) turns each `\` into `/` and drops empty segments, so `\\server\share\app` becomes
`/server/share/app`, or is put below the working directory, and the modes end with `file or directory not found`. `Path` writes a share
path with `\` throughout, and the helpers of `--module-names` cut paths at `/` (`_mn_parent`, `_mn_base`, `_mn_walk`), so they cannot take
what `Path` writes as it is.

## To do

One form for a share path in these helpers, and a case on a Windows runner (`\\localhost\C$\…` is a share there).
