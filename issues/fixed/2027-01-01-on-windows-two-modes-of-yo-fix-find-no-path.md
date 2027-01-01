# On Windows `yo fix --module-names` and `yo fix --spec-baseline` find no path

**Severity:** S2 (two modes of `yo fix` do nothing on Windows, whatever path they are given; nothing is damaged)

## Reproducer

On Windows, x64 and arm64, in the CLI cases `fix-module-names` and `fix-spec-baseline` (run 53055774117):

```text
$ yo fix . --module-names
yo: error: file or directory not found
$ yo fix ./new --spec-baseline
yo: error: fix: ./new is in no package: a spec-baseline.tsv stands beside a yo.toml, and there is none above it
```

`new/yo.toml` is there. In the same place `yo check src/main_app.yo` says none of its four warnings about names that are not kebab-case, and no
warning about an unused import is given on Windows. `yo fix <path>` without these modes is not affected.

## Root cause

`_resolve_for_match` (`src/cli.yo`) makes a path absolute, cuts it at each separator and writes `/` before each segment, the first one
included. So `C:\p\src` became `/C:/p/src`, which names no file. It was written for `--exclude`, where two such texts are compared with
each other and the fault cannot be seen. The module names, the spec baseline and the two warnings open what it returns. An absolute
path and one with backslashes went the same way, so no spelling helped.

`check`, `fmt`, `test` and `compile` open the path as it was typed, through `Path`, which knows drives and both separators. They had
only the missing warnings.

`yo add .\lib` and `yo add C:\lib` had a fault of the same family: `is_local_path` (`src/install-command.yo`) knew `./`, `../` and `/`
alone and said `Invalid package specifier`.

## Fix

A drive stays the first segment (`C:/p/src`), and `..` does not climb above it. `is_local_path` takes backslashes and drives, and
`yo.toml` gets `/`.

Tests: `tests/internal/compile.test.yo` ("a resolved path names the file") and `tests/internal/install-command.test.yo` on every system;
`scripts/path-spellings-test.sh` gives each command each spelling of a path and runs on Windows and macOS in `native.yml`.

A share path (`\\server\share`) is still not found by these modes:
`issues/2027-01-01-two-modes-of-yo-fix-do-not-take-a-share-path.md`.
