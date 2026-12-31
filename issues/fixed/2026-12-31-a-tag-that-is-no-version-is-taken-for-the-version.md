# A tag that is no version is taken for the version

**Severity:** S3

**Status:** fixed (v0.2.99).

`yo build` writes `Building <name> <version> → <output>`, and `yo doc` puts a version on its pages. Both asked git for
any tag. In a repository that also tags other things, such a tag is taken when it is the nearer one: after the release
`toolchain-22.1.8-2` of this repository, a build of the compiler said
`Building yo toolchain-22.1.8-2-613-gf2413e0bf6`, with `v0.2.97` behind it. It is that line and the documentation only:
`yo --version` comes from the manifest.

## Reproducer

```bash
git init -q p && cd p   # p: a project with a build.yo
git add -A && git commit -qm one && git tag v1.0
git commit -qm two --allow-empty && git tag toolchain-x
yo build                # Building p toolchain-x → …
```

## Root cause

`_git_version` (`src/build-runner.yo`) ran `git describe --tags --always`, and `detect_git_version`
(`src/doc-command.yo`) `git describe --tags --exact-match HEAD`, with no `--match`.

## Fix

The nearest tag that looks like a version (`v[0-9]*` or `[0-9]*`) wins; a project with no such tag is described by any
tag, as before, so `release-3` still works. The repository's own `scripts/build-site.yo` takes `v[0-9]*` only.

Test: `tests/cli-cases/version-from-git-skips-other-tags`.
