# Package sources and mirrors: where a dependency's bytes come from

> **Trued 2026-12-22 (backlog cleanup, against `origin/develop` `3a4b8df9ab`):** The status holds: stages 0 and 1 landed, and stage 2 is next and not built (no tarball source in `src/manifest.yo`, no `YO_MIRROR`, no `yo cache export` or `yo cache verify`). One stage 0 rider is still open: `issues/2026-12-02-yo-check-compile-and-test-resolve-a-dependency-through-a-stale-lock.md`. Stage 1's heading says "target v0.2.85"; it landed there.

**Status: BACKLOG, adopted by the maintainer 2026-12-02 from the build-system
audit; stage 0 landed in v0.2.84 (branch `v0284/buildfix`); stage 1 landed in v0.2.85
(branches `v0285/pkg1-a-hash` … `v0285/pkg1-e-add`; what it built is under "Stage 1").**
Stage 2 is next; stages 3 and 4 start only when their triggers (§3) fire.

The dependency surface itself (`yo.toml`, `yo.lock` v3, the resolver, the
content-addressed store, `yo add|install|update`, `yo cache`) is landed and is
authoritative in
[`reference/DEPENDENCY_MANAGEMENT.md`](../reference/DEPENDENCY_MANAGEMENT.md)
(its fetch half) and
[`archive/BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md`](../archive/BUILD_AND_DEPENDENCY_SYSTEM_REDESIGN.md)
(§4, the manifest and lock); the build runner is in
[`reference/BUILD_SYSTEM.md`](../reference/BUILD_SYSTEM.md). This plan cites
them and adds only what is new: more places a package can come from, and the
fixes that must land before any of them is trusted.

Evidence below comes from the 2026-12-02 audit of the build and package system,
run against `yo 0.2.82` in scratch directories. Labels: **reproduced** (run on
0.2.82), **read** (from source only), **cited** (an external page fetched that
day), **unverified** (not checked; marked where it appears).

## 1. The problem

**GitHub is not required.** Any git remote works. Reproduced:
`{ git = "https://codeberg.org/Codeberg/avatars", version = "^1" }` and
`{ git = "https://git.sr.ht/~sircmpwn/scdoc", tag = "1.9.7" }` both install and
lock; local paths work; ssh remotes are passed to `git` as written (read). What
is GitHub-specific is only the `yo add user/repo` shorthand. Not supported: a
tarball URL (`{ url = "…" }` is `unknown key "url"`, reproduced). A working
`git` binary is required.

**Which GitHub limits apply.**

| Limit | Applies to dependency fetches? |
| --- | --- |
| REST API: 60 requests an hour unauthenticated per IP, 5,000 authenticated ([rate limits](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api)) | **No.** `src/fetch.yo` never calls the API (read). Since v0.2.84 the toolchain does not either: `yo version list --remote` reads tags with `git ls-remote` and the update check reads the `/releases/latest` redirect ([`reference/VERSION_MANAGEMENT.md`](../reference/VERSION_MANAGEMENT.md), "Update notice"); only the installers' fallback lookup still does |
| Anonymous git over HTTPS. Unauthenticated HTTPS clones are named as subject to rate limits since 2025-05-08 ([changelog](https://github.blog/changelog/2025-05-08-updated-rate-limits-for-unauthenticated-requests/)); since 2026-10-19 GitHub "may temporarily require authentication for some clones and fetches of public repositories over HTTPS" during unusual traffic, while SSH and authenticated HTTPS are unaffected ([changelog](https://github.blog/changelog/2026-10-19-some-git-over-https-may-temporarily-require-authentication)). No number is published | **Yes, this is the one that matters.** `ls-remote` and `clone --mirror` are exactly this traffic |
| Source archives (`codeload`, `/archive/<ref>.tar.gz`) | **Unverified** whether the same controls apply; neither changelog entry names them. Their bytes are not guaranteed stable ([2023 note](https://github.blog/open-source/git/update-on-the-future-stability-of-source-code-archives-and-hashes/)), which is irrelevant to a design that hashes the extracted tree |
| Release assets: under 2 GiB a file, no bandwidth limit ([about releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)) | Used for toolchain bundles, not packages |

**Is it a real problem today?** No failure is recorded: nothing in `issues/`
mentions a throttled or refused dependency fetch, and with a lock and a warm
store an install touches the network zero times. The exposure is a cold store
on a shared address, and Yo's own CI is the first place it would show: the
`install-deps` action runs `yo install --locked` in 15 `test.yml` jobs and in
six other workflows, each an anonymous full clone of markdown-yo on a fresh
runner with no store cache (the audit's count, 2026-12-02). When GitHub's
protection triggers, Yo fails fast with `E1501 git clone --mirror failed`, which
is correct since no prompt can be answered, but it has no retry and no
supported way to supply a token. A workaround that should work today, untested:
`yo` shells out to `git` and only disables prompts, so a credential helper or a
`url.<base>.insteadOf` rewrite in the user's git configuration is still
consulted. Whether a `git clone` inside an Actions checkout inherits the
checkout's credentials is **unverified**; assume it does not.

**The weak point that gates everything else.** The `integrity` in `yo.lock`
gives one value to different trees (§3, stage 1). That is tolerable while the
only source is the origin remote over TLS. It is not tolerable the day a mirror
is trusted "because the lock's hash protects us".

## 2. Why not jsDelivr

jsDelivr serves any public GitHub repository at
`cdn.jsdelivr.net/gh/<user>/<repo>@<ref>/<file>`, with "no limits on bandwidth
or number of requests" ([README](https://github.com/jsdelivr/jsdelivr/blob/master/README.md)),
but only file by file (a package of N files is N requests after a listing call),
and its [Terms of Use](https://github.com/jsdelivr/jsdelivr/blob/master/Terms%20of%20Use.md)
prohibit "scraping large amounts of otherwise infrequently accessed content",
where requesting unique files across hundreds of packages for more than a few
minutes "may be considered abuse": a cold `yo install` in CI is that pattern.
Further limits: no file over 20 MB and no package over 150 MB by default for
GitHub sources, some extensions blocked, GitHub only, ranges and `latest` cached
7 days. As a fallback it would be technically safe (Yo hashes what it gets) but
the least efficient entry in any chain and would need jsDelivr's agreement. Not
built on.

## 3. The staged path

Each stage stands alone: no stage needs a service to run before stage 3.

| Stage | Release | Size | Start trigger |
| --- | --- | --- | --- |
| 0. Build correctness | v0.2.84 | S | adopted; starts now |
| 1. Hash, token, lighter fetches, CI cache | v0.2.85 (landed) | M | stage 0 landed (the hash fix needs the store verified on build) |
| 2. `url` sources, mirror chain, export/verify | after stage 1 | L | stage 1's lock v3 hash landed; a mirror must never be trusted before it |
| 3. Yo-run public mirror | not scheduled | M, plus operations | any one trigger in §4 |
| 4. Static index and `yo publish` | not scheduled | L | about fifty packages, or discovery/name collisions a real complaint |

### Stage 0 (v0.2.84, landed): the build gives right answers from the store it has

Three correctness bugs found by the audit, not hosting changes. All three make
`yo build` wrong today; each is filed under `issues/` with a test that fails
before the fix.

1. **A stale executable.** An executable is not relinked when a static library
   it links changes (reproduced with `tests/cli-cases/build-link-static`: the
   second `yo build run` prints the old answer, `YO_BUILD_NO_CACHE=1` the new
   one). The consumer's stamp holds its argv, its import lines and its own
   depfile; a linked library enters only as a path after `--extern`, so its
   contents are never hashed (`src/build-runner.yo`, the artifact stamp).
   Fix: add each linked library's recorded stamp (`<lib>.inputs-sha256`) to the
   consumer's `stamp_inputs`; the library is always built first. Shared
   libraries and `dep.artifact(…)` go through the same lines and are assumed
   affected (read).
   `issues/fixed/2026-12-02-an-executable-is-not-relinked-when-a-static-library-it-links-changes.md`.
   Landed: the stamp hashes the bytes of every `--extern` file (C sources,
   linked archives) and every linked shared library.
2. **`yo build --locked` ignores a changed pin.** After editing a dependency's
   `tag` in `yo.toml` without touching `yo.lock`, `yo build run --locked` exits
   0 and runs the old tree, while `yo install --locked` correctly fails with
   `E1503 --locked: yo.lock is out of date` (reproduced). `yo build` runs the
   resolver only when an import root is missing from the store, and a
   dependency's directory is looked up in the lock by name alone
   (`src/manifest.yo`); `yo check`, `compile` and `test` share that lookup.
   Fix: the pure check `locked_entry_satisfies` (`src/resolver.yo`) needs no
   network; run it over the direct dependencies wherever import roots resolve.
   On a mismatch `yo build` re-resolves (an error under `--locked`) and the
   other commands report "yo.lock does not satisfy yo.toml for `<name>`: run
   `yo install`". A CI job running `yo build --locked` then catches an edited
   manifest with an unedited lock.
   `issues/fixed/2026-12-02-yo-build-locked-accepts-a-lock-that-does-not-satisfy-yo-toml.md`.
   Landed: `yo build` runs the install resolution (`resolve_and_fetch`) on
   every build, which is the same check and the same re-resolve, not a copy of
   it. The other commands' report is not landed:
   `issues/2026-12-02-yo-check-compile-and-test-resolve-a-dependency-through-a-stale-lock.md`.
3. **A writable, unverified store.** Trees land with ordinary permissions, and
   only `yo install` re-hashes them: `yo build` skips `fetch_package` when every
   tree is present, so after editing a file inside `store/sha256/<hash>/`,
   `yo build run --locked` compiled and ran the edited code (reproduced). This
   is the remedy already recommended in
   `issues/fixed/2026-11-01-a-sweep-tool-wrote-into-the-content-addressed-store.md`
   and not yet landed. Fix: `chmod -R a-w` when a tree lands (Go's module cache
   does the same, cited), `yo cache gc`/`clean` restore write permission before
   deleting, and a landed tree is verified when a build uses it.
   `issues/fixed/2026-12-02-yo-build-uses-a-modified-store-tree-and-trees-are-writable.md`.
   Landed: trees land read-only; every build re-hashes the trees it uses
   (about 60 ms CPU for markdown-yo, so no cheaper check was needed) and a
   modified tree is E1504 naming `yo install`.

   The issue docs carry the exact reproducers and error text; this plan does
   not repeat them.

### Stage 1 (target v0.2.85): the identity of a tree is right, and a fetch survives GitHub

1. **The integrity hash (lock v3).** `compute_content_hash` (`src/fetch.yo`)
   streams `file:<path>\n` followed by the raw content with no length, so
   content can imitate a header; CR-LF-normalizes every file whether or not it
   is text; skips directories whose name starts with `.` although they are
   extracted into the store; and ignores mode bits. Reproduced: six distinct
   local packages landed in three store directories (files `a`=`X`, `b`=`Y` vs
   one file `a`=`Xfile:b\nY`; `blob.bin` = `A\r\nB` vs `A\nB`; `.h/x` = `one`
   vs `two`), and the second package to land is silently served the first one's
   bytes. New versioned hash `yo1-sha256-…`, built the way Go's `h1:` is
   ([dirhash](https://pkg.go.dev/golang.org/x/mod/sumdb/dirhash)): one line per
   file, `<sha256 of the content>  <path>\n`, sorted, then hashed, over every
   file including dot-directories, with no mode bits (a store tree carries none: every
   file lands `0444` and every directory `0555`, so a tree is a function of its hash on
   every host), with no CR-LF folding. Identical bytes on Windows come from extracting with
   `-c core.autocrlf=false`, not from normalizing in the hash. The lock becomes
   v3 (it also records the tree's `size`); a v2 hash is recomputed by the next
   `yo install`.
2. **Token pass-through and one retry.** When `GITHUB_TOKEN` or `GH_TOKEN` is
   set, send it to `github.com` HTTPS remotes (the installers already read both,
   `scripts/install.sh`); a general `YO_GIT_TOKEN_<HOST>` for other forges. One
   retry with backoff on a failed fetch. A refusal says what happened: "the
   remote asked for authentication: set GITHUB_TOKEN or use an ssh URL".
3. **Lighter fetches.** Today: a full-history `git clone --mirror` where one
   commit's tree is needed, and three round trips per new dependency (`ls-remote
   --tags` in the resolver, a second `ls-remote` for the chosen tag whose answer
   was already in hand, then the clone; two small packages from Codeberg and
   sourcehut took 21 s of wall time and 0.4 s of CPU on a loaded box). Resolve
   the commit from the tag list already fetched; `git fetch --depth 1 <url>
   <commit>` into a bare repository, falling back to the full fetch when a
   server refuses; take the machine-wide store lock only around the rename into
   the store (today it is held through the clone); fetch independent packages
   concurrently. A mistyped tag should read "tag or branch `<ref>` not found",
   not "commit … could not be fetched" (audit finding L3).
4. **CI store cache.** One `actions/cache` step in `.github/actions/install-deps`,
   keyed on `yo.lock`, turns the sixteen or more anonymous clones of each
   develop push into none. The recipe goes into the user docs for users' own CI.
5. **Smaller items.** `yo add host/owner/repo` for any host (today
   `codeberg.org/user/repo` is "Invalid package specifier", reproduced); package
   identity canonicalized (strip `.git` and a trailing `/`, lower-case the host)
   before comparing and before keying a mirror.

Landed (v0.2.85), with what differs from the items above:

- Item 1: `compute_content_hash` (`src/fetch.yo`) is the yo1 hash; `yo.lock` is format 3
  (`integrity`, `size`). No mode bits, per the 2026-12-04 ruling: a filesystem cannot report
  git's executable bit on Windows, so the store holds none (files `0444`, directories `0555`),
  and trees are checked out with `core.symlinks=false` (a link in a tree is a hash error). The
  format 2 reading went in v0.2.93: such a lock is regenerated by `yo install`, as a format 1 one is.
  `issues/fixed/2026-12-02-the-integrity-hash-gives-one-value-to-different-trees.md`.
- Item 2: the token goes to git as `GIT_CONFIG_*` environment (`http.https://<host>/.extraheader`,
  Basic `x-access-token:<token>`), never in an argument list. The retry is for network remotes
  only, and not after a login refusal.
- Item 3: a new remote is a `git init --bare` repository; `ensure_commit` fetches `--depth 1
  <url> +<commit>:refs/yo/<commit>` (and `refs/yo/ref/<ref>`, which `--offline` reads), and
  the full fetch of branches and tags is the fallback. Each remote has its own lock
  (`git/<key>.lock`, swept with its mirror); locks are polled (`LOCK_NB`), since the resolver's
  per-round package tasks share one thread. An abbreviated `rev` still works (fetched through
  the fallback and locked as its full id). The mistyped-tag message does not list the
  remote's tags. `issues/fixed/2026-12-02-a-mistyped-tag-is-reported-as-an-unfetchable-commit.md`.
- Item 4: `.github/actions/install-deps` caches `store/` only (mirrors and tag lists are not
  needed once the trees are there) and passes `GITHUB_TOKEN`.
- Item 5: `canonical_remote` (`src/cache.yo`) keys every per-remote artifact (`url_key`) and
  decides "same package"; a local path and a `file://` URL keep their `.git`.

### Stage 2: sources become interchangeable; still no service to run

1. **Tarball sources**: `{ url = "https://….tar.gz" }`, fetched over HTTPS,
   unpacked, hashed with the stage-1 hash, locked. No `git` needed for such a
   package. This is Zig's model ([`build.zig.zon`](https://github.com/ziglang/zig/blob/master/doc/build.zig.zon.md)):
   the hash is the identity and the URL is one possible mirror of it.
2. **A mirror chain**, `YO_MIRROR` or `[fetch] mirrors` in the user config,
   consulted by integrity before the origin. **The rule that keeps it safe: a
   mirror may serve bytes only for a hash the lock already records.** Every
   answer is hashed against the lock; a mismatch is discarded and the next
   source tried. First resolution (and `yo update`) always asks the origin for
   tags, as in Zig and as Cargo does for git dependencies; a mirror's optional
   `tags/` entry may stand in for the origin's tag list but never for a hash.
   A mirror is a static file tree, so a bucket, a Pages site or a directory all
   qualify (Go's observation, [modules reference](https://go.dev/ref/mod)).
3. **`yo cache export <dir>`** writes that tree for a project's lock; it is also
   the vendoring story (a `file://` mirror checked into the repository).
   **`yo cache verify`** re-hashes every store tree and reports those that do not
   match their name.

### Stage 3 (trigger-gated): a Yo-run public mirror

Triggers, any one: a report of dependency fetches failing in CI that tokens do
not solve; roughly twenty packages maintained by people other than the
maintainer; an origin repository disappearing from under a published package.
Then an object-store bucket behind a CDN, filled on first request, placed first
in the default chain. Storage is negligible (the audit's whole store was 93 MB,
mirrors 0.2 to 3.4 MB each; Cloudflare R2 lists $0.015 per GB-month with free
egress and a 10 GB free tier, [pricing](https://developers.cloudflare.com/r2/pricing/)).
The real cost is operations: takedowns, malware reports, uptime. Decide the
retention and takedown policy before turning it on.

### Stage 4 (about 50 packages): a static index, then `yo publish`

The static index the redesign sketched (§4.10 of the archived redesign: name to
repository, versions, and each version's dependencies and integrity) gives short
names, search, yanking, and resolution without cloning every candidate to read
its manifest. Trigger: discovery or name collisions becoming a real complaint,
or about fifty packages. `yo publish` arrives with it. A hosted registry with
accounts and uploads only after that, if ever; there is none before.

*Order (from the archived `POST_VBD_PLAN` §5, recorded here 2026-12-25):* after
NO_LIBC_BY_DEFAULT P9. That flip changes what every published binary links, so
an index opened before it holds packages whose build expectations then change.

## 4. The surface this implies (sketch, stage 1 and 2)

`yo.toml`: one new source kind, nothing else changes.

```toml
[dependencies]
markdown-yo = { git = "https://github.com/shd101wyy/markdown-yo", version = "^0.0.32" }
json-yo     = { git = "https://codeberg.org/alice/json-yo", tag = "v1.2.0" }
sqlite-yo   = { url = "https://example.org/dist/sqlite-yo-1.4.0.tar.gz" }
mylib       = { path = "../mylib" }
```

`yo.lock` v3: the new hash, the unpacked size, and a `url+` source. `size` lets
a client refuse an oversized mirror answer before hashing it (Zig packs the same
number into its hash). A tarball's `version` comes from its own `yo.toml`.

```toml
version = 3

[[package]]
name = "markdown-yo"
version = "0.0.32"
source = "git+https://github.com/shd101wyy/markdown-yo#v0.0.32"
commit = "53ed6c97acddf248609376808dc8babfcfbef390"
integrity = "yo1-sha256-…"
size = 412345

[[package]]
name = "sqlite-yo"
version = "1.4.0"
source = "url+https://example.org/dist/sqlite-yo-1.4.0.tar.gz"
integrity = "yo1-sha256-…"
size = 2203114
```

User configuration and environment:

```toml
# ~/.config/yo/config.toml; YO_MIRROR overrides the list
[fetch]
mirrors = ["https://mirror.example.org/yo", "direct"]   # tried in order; "direct" is the origin; "off" forbids it
```

```text
YO_MIRROR=https://mirror.example.org/yo,direct     comma: fall through on 404 only
YO_MIRROR=file:///srv/yo-mirror|direct             pipe: fall through on any error
GITHUB_TOKEN / GH_TOKEN                            sent to github.com HTTPS remotes (stage 1)
```

The mirror layout is static and immutable:

```text
<base>/tree/sha256/<64 hex>.tar.gz     the tree whose yo1 hash is <hex>
<base>/tags/<host>/<owner>/<repo>      optional: a recent `ls-remote --tags` answer
```

| Command | Change |
| --- | --- |
| `yo add <spec>` | also `host/owner/repo` and an `https://….tar.gz` (or `.zip`) URL, written as `{ url = … }` |
| `yo install` | for each locked package absent from the store: each mirror by integrity, then the origin; every answer hashed against the lock |
| `yo install --locked` on a fresh clone | needs no origin at all when a mirror has the trees |
| `yo update` | asks the origin (or a mirror's `tags/` entry) for tags; never trusts a mirror for a hash the lock does not yet hold |
| `yo cache export <dir>` | writes the mirror layout for the current lock |
| `yo cache verify` | re-hashes every store tree and reports mismatches against the directory name |
| `yo publish` | stage 4 only |

## 5. Rejected alternatives

- **jsDelivr as the primary source or the default mirror.** §2.
- **A hosted registry now** (crates.io or JSR style). Accounts, tokens, upload
  storage, moderation, name disputes and availability are a large standing cost
  for one maintainer, and worth it only with an ecosystem. The static index at
  stage 4 gets short names and search without a service; `yo publish` follows
  it, not the other way round.
- **GitHub API based resolution** (releases or tags through the REST API). It
  would put dependency fetches under the 60-requests-an-hour limit that does not
  apply to them today, tie the package system to one forge, and do nothing for
  the actual exposure (anonymous clones). A forge-specific archive fast path stays
  possible later as an optimization of the `url` source, with the hash check
  turning a repository that uses `export-ignore`/`export-subst` into a fallback
  rather than a risk.
- **A checksum database** (Go's sumdb) before there are enough independent users
  for "the first fetch was tampered with" to be a realistic threat.

Reference points, **unverified in detail**: SwiftPM, the closest relative of
Yo's current design (git URLs, versions from tags), later specified a registry
protocol because clone-based resolution scaled poorly; Meson's wrap files carry
a `source_fallback_url` beside the hash, the same "hash is the identity,
locations are interchangeable" idea in its smallest form.

## 6. Not decided here

- Whether stage 3's mirror is run by the maintainer or by a third party, and its
  takedown policy: decided before stage 3 starts, not now.
- The audit's other build findings (the `BuildModule.link` / `dep.module()`
  no-ops, no way to compile a C file in a build, the evaluation paid by every
  `yo build`, the sequential scheduler, `TestSuite.target`, pkg-config misses)
  are not package-source questions; they are filed or backlogged on their own.
