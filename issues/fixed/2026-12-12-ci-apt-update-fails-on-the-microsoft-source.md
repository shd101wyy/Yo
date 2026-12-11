# `apt-get update` fails on the runner image's Microsoft source (403)

**Severity:** S3 — CI infrastructure: random Linux jobs fail before any Yo code runs.

**Status:** FIXED 2026-12-12.

## Symptom

On the Ubuntu 26.04 runner image, a job's dependency step exits 100:

```text
E: Failed to fetch https://packages.microsoft.com/ubuntu/26.04/prod/dists/resolute/InRelease  403  Forbidden [IP: 13.107.246.40 443]
##[error]Process completed with exit code 100.
```

Seen on develop on 2026-12-11 in three jobs of two runs: `CLI cases (gates_fast GATE 7, stripe 2/3)` (run 48808368007), `test-wasm32_emscripten shard 0/2` and `Evaluator memory ratchet (work)` (run 48827773044).

## Root cause

`issues/fixed/ci-apt-update-fails-on-an-unused-third-party-source.md` removed the image's third-party apt sources before every `update`, but its `rm` names only the Google lists. The 26.04 image also configures `packages.microsoft.com`, which answers 403 for `resolute`, and `apt-get update` exits 100 when any configured source fails. This repo installs only from Ubuntu's archives.

## Fix

Every `rm` before an `apt-get update` (33 sites in `.github/`) also removes `/etc/apt/sources.list.d/*microsoft*.list` and `*microsoft*.sources`.
