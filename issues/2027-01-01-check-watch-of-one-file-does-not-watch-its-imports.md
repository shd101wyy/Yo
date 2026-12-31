# `yo check <file> --watch` does not see a change in a module that the file imports

**Severity:** S3

Found 2027-01-01 with a stage 2 of v0.2.99's second batch, while an edit in markdown-yo was measured.

```bash
yo check src/main.yo --watch
# watch: watching 1 file(s), polling every 200ms — Ctrl-C to exit
```

An edit in `src/block/hr.yo`, which `src/main.yo` imports through other modules, starts no round. `yo check src --watch`
watches the 73 files of the directory, and the same edit is checked again in 2.4 s. `yo build --watch` watches every file
that it read.

**Cause.** The watch polls the files that the command line names (`src/cli.yo`, the watch loop of `run_check`), and not
those that the check evaluated.

**Repair.** Take the list of evaluated modules that belong to the project, as `yo build --watch` does. A case in
`tests/internal/check-watch.test.yo` that edits an imported module fails before it.
