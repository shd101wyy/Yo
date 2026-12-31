# `yo version install` leaves an empty `yo_tmp_XXXXXX` directory behind when the download throws

**Severity:** S3 — every failed download (no network, DNS failure) leaves one empty directory under `~/.cache/yo/versions/`; harmless individually, but 39 of them had accumulated on the reporting machine, next to the real version directories (found by the 2026-12-02 build-system audit).

**Fixed (2026-12-31):** a download that throws leaves nothing in the version cache with yo-b1b (e298e7ce56); the repairing commit was not identified. Pinned by the CLI case `version-install-failed-download-leaves-nothing`.

## Reproducer

A private `HOME` and no network (a network namespace without interfaces):

```sh
unshare -rn env HOME=$PWD/home PATH=$PATH yo version install 0.2.81
ls -la home/.cache/yo/versions
```

## Output (yo 0.2.82, 2026-12-02)

```text
Downloading Yo v0.2.81 (yo-v0.2.81-x86_64-unknown-linux-musl) from GitHub Releases...
yo: error: DNS lookup failed for github.com: temporary resolver failure
```

rc 1, and:

```text
total 12
drwxr-xr-x 3 yiyiwang yiyiwang 4096 Dec  2 22:22 .
drwxr-xr-x 3 yiyiwang yiyiwang 4096 Dec  2 22:22 ..
drwx------ 2 yiyiwang yiyiwang 4096 Dec  2 22:22 yo_tmp_Kofjda
```

## Expected

No `yo_tmp_*` directory survives a failed `yo version install`.

## Root cause

`TempDir.new_in(<versions dir>, …)` creates the staging directory (`src/version-cache.yo:660`); `_cleanup_failed_download` runs on the HTTP-status paths (`:697-741`: 404, >= 400, extraction failure, unexpected layout) but not when `_download_file` itself throws (`fetch_with` raising on DNS or connection errors), because the throw leaves the async body before any cleanup runs. (A hang followed by a kill leaves one too, which cannot be fixed in-process.)

## Fix direction

Clean up on the throwing path too: remove the staging directory from a handler around the download, or stage under a fixed name that the next install clears (the file's comment notes that catch-and-continue inside `io.async` closures is not expressible, so a pre-step sweep of stale `yo_tmp_*` directories older than the running install is the simplest correct shape).

## Test (to land with the fix)

A cli-case (network-less, via an unresolvable releases URL) or `tests/internal` case asserting the versions directory has no `yo_tmp_*` entry after a failed install. It fails today.
