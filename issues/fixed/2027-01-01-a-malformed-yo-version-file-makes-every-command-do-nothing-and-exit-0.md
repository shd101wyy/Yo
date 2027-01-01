# A malformed `.yo-version` file makes every command do nothing and exit 0

**Severity:** S1 — `yo check`, `yo test`, `yo build` and `yo compile` print nothing and report success without looking at a file, so a project with a mistyped pin has a green CI that tests nothing.

**Status:** FIXED 2027-01-01 (v0.2.99): the error comes out, as in `yo version`. Test: `tests/cli-cases/a-malformed-version-pin-is-an-error`. In the published v0.2.98 too.

Found on 2027-01-01 in the docs sweep for v0.3.0, with the compiler built from `v0300/docs-sweep` (5cfecd1a64). `docs/en-US/VERSION_MANAGEMENT.md` says that `latest` is not supported in the file.

## Reproducer

```bash
mkdir t && cd t
echo 'x := nonsense(' > bad.yo
echo latest > .yo-version      # also: `0.2`, `0.2.x`, an empty line
yo check bad.yo; echo "rc=$?"  # prints only: rc=0
yo test .; echo "rc=$?"        # prints only: rc=0
```

`yo version` in the same directory reports the mistake and exits 1:

```text
yo: error: Invalid version "latest" in .yo-version. Specify a concrete version number (e.g., 0.2.98).
```

## Root cause

The dispatch before every subcommand in `src/cli.yo` leaves the whole program when the file cannot be read as a version:

```yo ignore
pinned_opt := match(io.await(read_yo_version(Path.new(dispatch_cwd.as_str()), io)), .Ok(v) => v, .Err(_pe) => return(.Ok(())));
```

`return(.Ok(()))` is the command's own success. The error has to come out (`.Err(pe) => return(.Err(pe))`), as it does in `yo version`. A test: a cli-case that runs `check` and `test` under `.yo-version` files with `latest`, `0.2` and an empty line, and expects the message and rc 1. `_project_pin`, which reads the same file for the update notice, may go on ignoring it.
