# A mistyped tag in `yo.toml` is reported as an unfetchable commit

**Severity:** S3 — misleading diagnostic: `{ git = "…", tag = "v9.9.9" }` where no such tag exists says "commit v9.9.9 … could not be fetched (not reachable from any ref…)", which sends the user to look for a rewritten history instead of a typo (found by the 2026-12-02 build-system audit).

## Reproducer

The project of `issues/fixed/2026-12-02-yo-build-locked-accepts-a-lock-that-does-not-satisfy-yo-toml.md` (the remote has tags `v1.0.0` and `v2.0.0` only), with the pin changed to a tag that does not exist and no lock:

```toml
[dependencies]
mylib = { git = "../mylib.git", tag = "v9.9.9" }
```

```sh
yo install
```

## Output (yo 0.2.82, 2026-12-02)

```text
Found 1 dependency(ies) in …/app/yo.toml:
  - mylib (../mylib.git @ tag v9.9.9)
Resolving dependencies...
fatal: couldn't find remote ref v9.9.9
error[E1501]: commit v9.9.9 of …/mylib.git could not be fetched (not reachable from any ref, and the remote refuses direct commit fetches)
help: run `yo explain E1501` for more information
```

rc 1.

## Expected

An error that says the tag was not found, for example:

```text
error: tag or branch `v9.9.9` not found at …/mylib.git
```

(ideally listing the tags the remote does have).

## Root cause

`resolve_git_ref` (`src/fetch.yo:386-400`) runs `git ls-remote -- <url> <ref> <ref>^{}`; an empty answer is treated as "the ref is already a commit SHA" (`// Assume ref is already a commit SHA`, `return(owned_ref.clone())`), so the typo travels on as a commit and fails later in `ensure_commit` with the commit-shaped message.

## Fix direction

Accept the empty answer as a commit only when the ref is a 40- or 64-hex string; otherwise raise "tag or branch `<ref>` not found at `<url>`".

## Test (to land with the fix)

A `tests/internal/fetch.test.yo` (or cli-case) asserting the error names the missing tag and does not say "commit". It fails today.
