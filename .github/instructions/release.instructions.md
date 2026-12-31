---
description: "Use when cutting, resuming or publishing a Yo release: the green-battery condition, a cancelled Release run, the ROADMAP update and the release notes."
---

# Releases

- **Cut only when develop's `test.yml` battery, its `native.yml` run AND its `backend-c.yml` run are green on the exact tip** (release.yml's gate checks the three). Diff the code directories against each run's head; do not reason from run ordering. Empty ⇒ covered; otherwise wait for a battery on the new tip:

  ```bash
  git diff --stat <battery-head-sha>..origin/develop -- src/ std/ tests/ .github/ scripts/ build.yo
  ```

- **NEVER cancel a `Release` run; check the workflow name before every cancel.** A Release cancelled after its `release` job (version bump pushed, draft created) leaves a half-released repo: a draft with no tag, `src/version.yo` bumped, `SEED_VERSION` not.
  - **Resume** by dispatching Release with `bump=none` (re-releases the version already in `src/version.yo`), not by a re-run.
  - **Then fix the draft's target before the publish job runs**: GitHub keeps the dead run's `target_commitish` (the bump commit), so the tag would land on a commit the bundles were not built from. A draft's target is mutable until tagged:

    ```bash
    gh api -X PATCH repos/:owner/:repo/releases/<draft-id> \
      -f tag_name=v<version> -f target_commitish=$(git rev-parse origin/develop) \
      --jq '{tag_name,target_commitish,draft}'
    ```

    Send `tag_name` on every draft PATCH (a body-only PATCH resets it to `untagged-…`, and the publish job finds the draft by `tag_name == "v<version>" and .draft`). Re-read it and confirm `draft: true`.
- **Read the warnings of the six bundle jobs.** A bundle whose image of std could not be written or is not used ships all the same, and every run of it evaluates std (`COMPILE_TIME.md` §5.4): that is a bug to file, not a reason to stop the release.
- **Update `plans/ROADMAP.md` right after publishing, in a docs PR.**
  - Remove the release's row from the "Now" table, and its "piece by piece" list, and update the `Last published:` line (version, date, release-notes link); the roadmap keeps no table of shipped releases.
  - Move each item that slipped to the next release's row, and update its plan doc's status line in the same PR.
  - Bump the `**Updated**` date.
  - Keep the table in one piece: a blank line under its header ends it, and the rows render as text.
  - A release is not finished until its row is gone and `Last published:` names it.
- **Curate the release notes right after publishing.** The workflow writes line 1 (`Patch|Minor release vX.Y.Z`), a `## Changes` holding only the last squash commit's raw message, and the fixed `## Native bundles (bootstrap seed chain)` section. Rewrite only `## Changes` (model: `gh release view v0.2.38 --json body --jq .body`):

  ```bash
  gh release view vX.Y.Z --json body --jq .body > /tmp/old-body.md   # keep the original
  gh release edit vX.Y.Z --notes-file /tmp/new-body.md
  gh api repos/:owner/:repo/compare/vPREV...vX.Y.Z --jq '.commits[] | .sha[0:9] + " " + (.commit.message | split("\n")[0])'
  gh pr list --state merged --limit 60 --json number,title,body,mergedAt   # filter on the two tags' publish times
  ```

  - Line 1 and `## Native bundles` stay byte-for-byte.
  - `###` sections by audience, dropping empty ones: Type checking; Toolchain for agents (CLI, LSP, test runner, diagnostics); Compile and codegen; Async runtime; Build system and verification; Compiler performance and memory (always measured before → after); then `### Breaking changes` (from v0.3.1: each program that compiled on the previous release and is now rejected or means something else, with the `yo fix` flag or the diagnostic code that repairs it; `plans/ROADMAP.md`, "Changing the surface in 0.3.x"), `### Retracted claims` (an earlier published sentence, badge or number that was wrong: what it said, what is true, which PR fixed it) and `### Known open issues filed this cycle` (backticked `issues/<name>.md` paths open at the tag, no PR refs).
  - One bullet per user-visible change: what a user observes first, the mechanism after a dash, then `(#NNN)`. Omit plans-only and CI-only PRs; a research PR appears only through what it made observable.
  - No `*` commit bullets, no `Co-Authored-By` trailers, no AI attribution.

## The profile of the shipped compilers

The Linux, macOS and windows-x64 compilers are compiled twice in their own job: `scripts/release-profile.sh` builds the C
to count what it runs, runs 21 programs with it, and builds the same C with the counts
(`plans/backlog/COMPILE_TIME.md` §7.4). windows-arm64 is compiled plain: LLVM has no counting runtime for it.

- **Train on the C that ships, with the clang that compiles it.** A profile finds a function by its C name and by the shape
  of its code, and clang is silent about a function without counts. A profile of another stage, release or architecture
  is not used, and none is kept in the repository.
- The script fails the job when more than 1% of the functions have no counts that fit, when a training program writes no
  counts, and when the compiler emits other C for the training programs than the counting build. Do not raise the limit:
  find out why the two builds saw different C.
- To release without it, dispatch with `profile=false`. A legacy `musl_recipe` needs that.
- A program added to the training must not be one that the gain is measured on (the list is in the script).

## The musl of the shipped Linux `yo`

- `release.yml` builds it in `alpine:3.20`, whose musl lacks two security fixes (read on 2026-12-31). `src/`, `std/` and the libraries
  linked into `yo` must therefore not call `getifaddrs`, `if_nameindex` (OVE-20261229-0001) or `regcomp` (CVE-2026-107891, second
  part) before the image moves to 3.24 or later. v0.2.97 has none of them; `nm <bundle>/bin/yo | grep -E ' (getifaddrs|if_nameindex|regcomp)$'`
  must print nothing.

## Notices of the work by others

Every archive holds `THIRD-PARTY-NOTICES.txt`, and the portable C has it as a comment on top. `scripts/assemble-bundle.sh` stops the
bundle job when it is missing or does not fit the versions in use. A change of what is linked into `bin/yo`, or of the version of
markdown-yo, Alpine, Lean, Unicode or mimalloc, updates the file and `plans/reference/THIRD_PARTY_LICENCES.md` in the same PR.

## Publishing the bundled toolchain

The toolchain has its own version (`toolchain-id` in `toolchain.lock`) and its own release tag, `toolchain-<id>`. A Yo
release does not change it. `.github/workflows/toolchain.yml` builds it and publishes nothing. To publish one:

1. Run the workflow by hand on the commit that has the pins (`gh workflow run toolchain.yml --ref <branch>`, about three
   hours) and read its summary: the `archives` and `prove` jobs are green on both architectures.
   Compare each `manifest.tsv` with that of the last published archive: every file whose hash changed needs a reason.
   **No file may hold a path of somebody's home directory.** A compiler writes the names of sources and objects into what it
   makes, and an archive built on a person's machine then has the user's name inside. `assemble.py` refuses such a file in
   an archive, on every host; Alpine's own `/home/buildozer/aports/` is let through. Anything else that was built outside CI
   and goes out is searched by hand first: `strings -a <file> | grep -E '/(Users|home)/'`.
2. Create the release from that run's artifact, as a pre-release so that it never becomes "latest":
   `gh run download <run> -n toolchain-archives -D out`, then
   `gh release create toolchain-<id> out/*.tar.xz --prerelease --target <commit> --title "C toolchain <id>"`.
3. Copy the `host` lines of the summary into `toolchain.lock` and into `toolchain_pins` (`src/toolchain.yo`), in one PR.
   `tests/internal/toolchain.test.yo` compares the two. From the next Yo release on, `yo` fetches it.

Never delete or replace the assets of a `toolchain-*` release: every released `yo` that pins it fetches it from there.
