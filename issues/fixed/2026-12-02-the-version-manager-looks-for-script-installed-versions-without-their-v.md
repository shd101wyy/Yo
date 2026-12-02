# The version manager looks for script-installed versions without their `v`

**Severity:** S3 — wrong listing and a needless download. A script-installed version
is listed as `v0.2.82` beside the same version from the cache, and is never marked
`(current)`. A `.yo-version` pin cannot see it, so the version is downloaded a second
time into the cache. Nothing fails.

## Reproducer

Lay a release bundle out the way `scripts/install.sh` does (`<prefix>/lib/yo/<tag>/`)
and run it with an empty version cache:

```bash
mkdir -p tmp/pfx/lib/yo tmp/emptycache
cp -r ~/.cache/yo/versions/0.2.82 tmp/pfx/lib/yo/v0.2.82
cd tmp && YO_CACHE_DIR=$PWD/emptycache ./pfx/lib/yo/v0.2.82/bin/yo version list
```

Verbatim, with yo 0.2.82:

```
Cached versions:
  v0.2.82
```

The expected output is `0.2.82 (current)`. On a machine that also has the version
cache, `yo version list` printed both `v0.2.80` and `0.2.80`, and both `v0.2.81` and
`0.2.81`.

## Root cause

Both install scripts name a version's directory by the release tag:
`scripts/install.sh` installs to `$PREFIX/lib/yo/$VERSION` with `VERSION=v0.2.82`
(a bare `--version` value gets a `v` prefix), and `install.ps1` does the same.
`src/cache.yo` `get_install_version_dir(version)` joined the bare version
(`<root>/0.2.82`), a directory that never exists. So `is_version_cached` and
`resolve_version_dir` never found a script-installed version, which is the case the
installer/cache unification (P3 item 1) was written for.
`_scan_versions_root` listed the directory names as they are, so `v0.2.82` neither
matched the running version nor deduplicated against the cache's `0.2.82`.

## Fix

`src/cache.yo` gained `install_tag_dir_name` (`v<version>`), which
`get_install_version_dir` now uses, and `version_of_install_dir_name`, which strips
the `v` when `_scan_versions_root` lists a directory. `yo upgrade` (v0.2.84) installs
into the same `v<version>` directories.

## Verification

`tests/internal/version-cache-names.test.yo`, "the install root names a version by its
tag", checks both names. Rerunning the reproducer with the fixed tree binary copied into
`tmp/pfx/lib/yo/v0.2.82/bin/yo` prints `0.2.82 (current)`.
