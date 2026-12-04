# Yo Version Management (`.yo-version`)

**Status: landed.** The sections from "Problem" to "Future Considerations" are the
original (TypeScript-era, npm-based) design record; the native-bundle cache replaced
the npm channel (`plans/archive/P3_DISTRIBUTION.md` item 2). The last section,
"Update notice and `yo upgrade`" (v0.2.84), is current. The user manual is
`docs/en-US/VERSION_MANAGEMENT.md`.

## Problem

When users pin their projects to a specific Yo version, the toolchain (CLI, LSP) must use
the correct version's compiler and standard library. Currently there is no version-pinning
mechanism — everyone runs whatever global `yo` they have installed. This causes:

1. **Reproducibility issues** — different developers may have different Yo versions.
2. **Incorrect go-to-definition** — the LSP resolves `import "std/string"` to the local
   `std/` directory, which may not match the version the project targets.
3. **No upgrade path** — there's no way to test a new Yo version without globally updating.

## Design

### `.yo-version` file

A plain-text file at the project root (next to `build.yo`) containing a single line:

```
0.1.12
```

Rules:

- Leading `v` is automatically stripped (`v0.1.12` → `0.1.12`).
- The version must be a valid semver string published on npm (`@shd101wyy/yo`).
- `latest` is **not** supported — it defeats the purpose of pinning.
- Invalid or unpublished versions produce a clear error with available versions.
- Whitespace and trailing newlines are trimmed.

### Version resolution

When any `yo` CLI command is invoked:

1. Walk up from `process.cwd()` looking for `.yo-version` (stop at filesystem root).
2. If not found → use the globally installed version (current behavior, no change).
3. If found → parse the version string.
4. Compare with the currently running version (`packageJson.version`).
5. If they match → proceed normally.
6. If they differ → download/cache the specified version, then re-exec the command
   using the cached version's `yo-cli.cjs`.

### Version cache

Versioned Yo installations are stored in the global cache directory:

```
~/.cache/yo/
  deps/               ← existing git dependency cache
  versions/           ← NEW: versioned Yo installations
    0.1.12/
      out/            ← compiled JS (yo-cli.cjs, etc.)
      std/            ← standard library for this version
      vendor/         ← vendored dependencies
      package.json
    0.1.13/
      ...
```

Download mechanism:

- Fetch the npm tarball: `https://registry.npmjs.org/@shd101wyy/yo/-/yo-<version>.tgz`
- Extract to `~/.cache/yo/versions/<version>/`
- First-time download prints a message: `Downloading Yo v0.1.12...`
- If already cached, no network request needed.

### CLI re-dispatch

At the very top of `yo-cli.ts`, before yargs processes any command:

```typescript
// Pseudocode
const pinnedVersion = findYoVersion(process.cwd());
if (pinnedVersion && pinnedVersion !== packageJson.version) {
  const cachedDir = await ensureCachedVersion(pinnedVersion);
  // Re-exec with the same arguments
  const cliPath = path.join(cachedDir, "out/cjs/yo-cli.cjs");
  const runtime = findRuntime(); // "node" or "bun"
  const result = execFileSync(runtime, [cliPath, ...process.argv.slice(2)], {
    stdio: "inherit",
    env: { ...process.env, YO_VERSION_DISPATCHED: "1" },
  });
  process.exit(result.status ?? 0);
}
```

Key details:

- `YO_VERSION_DISPATCHED=1` env var prevents infinite re-dispatch loops.
- `stdio: "inherit"` ensures transparent passthrough of stdin/stdout/stderr.
- Runtime detection: tries `node` first, then `bun`. If neither is found, prompts the user.
- Uses `child_process.execFileSync` for synchronous dispatch (CLI is inherently synchronous).
- The outer process exits with the same code as the inner process.

### LSP std path resolution

For go-to-definition on `import "std/XXX"`, the LSP needs the correct `std/` directory:

1. In `document-manager.ts`, `findStdPath()` currently walks up looking for `std/`.
2. **New behavior**: Before the walk-up, check for `.yo-version` in the workspace.
3. If `.yo-version` exists and specifies a non-current version:
   - Ensure the version is cached (download if needed).
   - Return `~/.cache/yo/versions/<version>/std/` as the std path.
4. If `.yo-version` matches the current version or doesn't exist → existing behavior.

This ensures that "Go to Definition" on `import "std/string"` opens the correct version's
`std/string.yo` file, not the development workspace's `std/`.

### CLI commands

#### `yo version` (new command group)

```bash
yo version                    # Show current Yo version and .yo-version if present
yo version pin [version]      # Create .yo-version in current directory
yo version install <version>  # Pre-download a specific version to cache
yo version list               # List all cached versions
yo version clean              # Remove all cached versions
```

**`yo version pin [version]`:**

- If `version` is specified: validates against npm registry, writes `.yo-version`.
- If no version: writes the currently running version to `.yo-version`.
- Example: `yo version pin 0.1.12` → creates `.yo-version` with `0.1.12`.

**`yo version install <version>`:**

- Downloads and caches the specified version without running anything.
- Useful for CI/offline environments.

**`yo version list`:**

- Shows locally cached versions.
- Marks the currently active version (from `.yo-version` or global).

**`yo version clean [version]`:**

- With no argument: removes `~/.cache/yo/versions/` directory (all cached versions).
- With a version argument: removes only that specific version from cache.
- Asks for confirmation first.

### Integration with `yo init`

`yo init` does not auto-create `.yo-version`. Users opt in via `yo version pin`
after project creation. The `.gitignore` template does NOT ignore `.yo-version` —
it should be committed when present.

## Implementation Plan

### Phase 1: Core version file + cache infrastructure

**New files:**

- `src/version.ts` — `.yo-version` file discovery, parsing, validation
- `src/version-cache.ts` — Version download, extraction, cache management

**Modified files:**

- `src/cache.ts` — Add `getGlobalVersionsCacheDir()` helper
- `src/yo-cli.ts` — Add re-dispatch logic at top, add `version` command group
- `src/init.ts` — Generate `.yo-version` in new projects

**Implementation details:**

`src/version.ts`:

- `findYoVersionFile(startDir: string): string | null` — walk up to find `.yo-version`
- `parseYoVersion(content: string): string` — trim, strip `v`, validate semver
- `getCurrentYoVersion(): string` — return `packageJson.version`

`src/version-cache.ts`:

- `getGlobalVersionsCacheDir(): string` — returns `<cache>/versions/`
- `isVersionCached(version: string): boolean` — check if version dir exists
- `downloadVersion(version: string): Promise<string>` — download from npm, extract
- `ensureCachedVersion(version: string): Promise<string>` — download if needed
- `listCachedVersions(): string[]` — list cached version dirs
- `cleanVersionCache(): void` — remove all cached versions

### Phase 2: CLI integration

- Add version detection + re-dispatch at top of `yo-cli.ts`
  (before `yargs` processes anything)
- Add `yo version` command group with subcommands
- Add `YO_VERSION_DISPATCHED` env var guard

### Phase 3: LSP integration

**Modified files:**

- `src/lsp/document-manager.ts` — Update `findStdPath()` to check `.yo-version`

### Phase 4: Tests + documentation

**Tests:**

- `src/tests/version.test.ts` — version file parsing, discovery, validation
- Test: valid version `0.1.12`
- Test: version with `v` prefix `v0.1.12`
- Test: whitespace trimming
- Test: invalid version errors
- Test: `.yo-version` discovery (walks up directories)
- Test: no `.yo-version` → returns null

**Documentation:**

- `docs/en-US/VERSION_MANAGEMENT.md`
- `docs/zh-CN/VERSION_MANAGEMENT.md`
- Update `README.md` with version management section

## Error Messages

```
Error: Yo version 0.1.99 specified in .yo-version is not available.
Available versions: 0.1.0, 0.1.1, ..., 0.1.14

Run `yo version pin 0.1.14` to use the latest version.
```

```
Error: Invalid version "latest" in .yo-version.
Specify a concrete version number (e.g., 0.1.14).
```

```
Downloading Yo v0.1.12 from npm...
Installed Yo v0.1.12 to ~/.cache/yo/versions/0.1.12/
```

## Cache Directory Layout (Updated)

```
~/.cache/yo/
  deps/                      ← git dependency cache (existing)
    repo-abc123def456/
  versions/                  ← versioned Yo installations (NEW)
    0.1.12/
      package.json
      out/cjs/yo-cli.cjs    ← CLI entry point for this version
      std/                   ← standard library
      vendor/                ← vendored deps (mimalloc, etc.)
    0.1.13/
      ...
```

## Security Considerations

- Only fetch from `registry.npmjs.org` — no arbitrary URLs.
- Validate that the downloaded package name matches `@shd101wyy/yo`.
- Tarball integrity is verified by npm's registry (SHA-512 in manifest).
- Never execute code from the tarball during download — only extract files.
- The re-dispatch uses `execFileSync("node", ...)`, not `exec(string)`.

## Future Considerations

- **Range specifiers** (`^0.1.0`, `~0.1.12`): Not supported initially.
  Could be added later, but concrete versions are simpler and more reproducible.
- **Auto-update**: `yo version update` could check for newer versions and
  update `.yo-version`. Not in initial scope.
- **CI integration**: `yo version install` pre-downloads for offline CI.
- **Multiple version files**: Like `.nvmrc`, we only look for `.yo-version`.
  No support for `package.json` engines field or similar.

## Update notice and `yo upgrade` (v0.2.84, approved 2026-12-02)

The maintainer approved an update notice that is on by default, with `yo version check`
and `yo upgrade` beside it.

**Source.** The newest release is read from the `Location` of
`https://github.com/<repo>/releases/latest` (a HEAD, redirects not followed:
`…/releases/tag/vX.Y.Z`). It is the web route, not the REST API, so it does not count
against the 60-requests-an-hour anonymous limit. It needs no workflow change and sends a
generic user agent (`yo`) and nothing that identifies the user. No telemetry is
collected. `yo version list --remote` moved off the REST API too: it reads the `vX.Y.Z`
tags with `git ls-remote --tags` (every release has its tag and a draft has none; on
2026-12-02 the tags and the API listed the same 142 releases). The releases Atom feed was
rejected because it lists only the newest ten.

**Never slows a command.** A command reads `<cache>/latest.json`
(`{"latest","url","checked_at"}`). When the answer is missing or at least 24 h old, the
command spawns `yo __update-check` detached (stdio null, not waited for). The child
first restamps the old answer, so the commands of the next seconds do not each spawn
one. It then asks with a 10 s timeout and rewrites the file atomically (temp file and
rename). The notice is shown from the file on a later run, never by waiting.

**Quiet where it would be noise.** The notice is off when `YO_NO_UPDATE_CHECK` is set
(any value but empty, `0` or `false`) or `CI` is set, when stderr is not a terminal,
under a non-human `--error-format` or a `--json…`/`--format json|sarif` flag, in
`yo lsp`, `yo version …`, `yo upgrade` and internal `__` subcommands, and in a process
re-dispatched by a `.yo-version` pin. The process that decides sets
`YO_NO_UPDATE_CHECK=1` for its children, so a `yo build` or `yo test` that runs `yo`
prints it at most once. `yo version check` prints whether the notice is on and why not.

**Respects pins.** The notice runs where the pre-dispatch has read `.yo-version`. In a
pinned project it compares the newest release with the pin and says
`yo version pin <latest>`, not `yo upgrade`.

**`yo upgrade` replaces only what the install script made.** `scripts/install.sh`
installs to `<prefix>/lib/yo/v<version>/` and symlinks `<prefix>/bin/yo`, and
`install.ps1` writes a `<prefix>\bin\yo.cmd` shim. `yo upgrade` does the same: it
downloads the bundle into the install root (staged beside it, so the move is a rename),
then replaces the symlink atomically or rewrites the shim. A binary that is not
script-installed (`get_install_versions_dir` is `.None`: a package manager's, a source
build, a version-cache copy) is not touched. The command then exits 1 with the install
options. The version cache is never made the default, because `yo version clean`
deletes it. A `<prefix>/bin/yo` that is a regular file is not overwritten. The old
version stays installed.

**Tests without the network.** `yo version check --offline` prints the recorded answer.
The cli-cases point `YO_CACHE_DIR` at a fixture `latest.json`. That makes the
comparison, the pin advice and every suppression reason deterministic, and it adds no
test-only switch to the binary. The pure pieces (redirect parsing, the cache file
codec, staleness, the notice text) are unit-tested in
`tests/internal/version-cache-names.test.yo`. The network paths (`yo version check`,
the background refresh, `yo upgrade`) are verified by hand.
